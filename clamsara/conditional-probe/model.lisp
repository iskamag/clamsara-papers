;;; Representation extensions live in the original representation owner's
;;; package. Only this file knows the hosted record's physical slots.
(in-package #:clamsara.probe.records)

(defclass conditional-model (record-model)
  ((borrow-epoch :initform 0 :accessor borrow-epoch)
   (borrow-start :initform nil :accessor borrow-start)
   (borrow-first :initform nil :accessor borrow-first)
   (borrow-second :initform nil :accessor borrow-second)
   (deactivation-fault :initform nil :accessor deactivation-fault)))

(defmethod initialize-object :after ((model conditional-model) start kind references payload)
  (declare (ignore kind references payload))
  (let* ((record (record-at model start)) (count (length (aref record 1))))
    (setf (gethash start (slot-value model 'records))
          (vector (aref record 0) (aref record 1) (aref record 2)
                  (make-array count :initial-element :strong)
                  (make-array count :element-type 'bit :initial-element 0)))))

(defun configure-fields (model object roles &key (active t))
  "Cold/setup operation, not a borrowed-location or GC mutation API."
  (let ((record (record-at model object)))
    (unless (= (length roles) (length (aref record 1))) (error "Role count mismatch"))
    (loop for role across (coerce roles 'vector) for index from 0 do
      (unless (and (member role '(:strong :weak :key :value))
                   (or (not (eq role :key))
                       (eq (nth (1+ index) roles) :value))
                   (or (not (eq role :value))
                       (and (plusp index) (eq (nth (1- index) roles) :key))))
        (error "Invalid conditional pair layout")))
    (replace (aref record 3) roles)
    (dotimes (index (length roles))
      (when (eq (nth index roles) :key)
        (setf (sbit (aref record 4) index) (if active 1 0)))))
  object)

(defmethod copy-object :after ((model conditional-model) object new-start)
  (let ((source (record-at model object)) (destination (record-at model new-start)))
    (setf (gethash new-start (slot-value model 'records))
          (vector (aref destination 0) (aref destination 1) (aref destination 2)
                  (copy-seq (aref source 3)) (copy-seq (aref source 4))))))

(defun borrowed-token (model start index)
  (+ (ash (borrow-epoch model) 32) (ash start 8) index))

(defmacro with-field-borrow ((model start first &optional second) &body body)
  `(progn
     (when (borrow-start ,model) (error "Nested model borrow is not admitted"))
     (when (= (borrow-epoch ,model) (ash most-positive-fixnum -32))
       (error "Borrow generation exhausted"))
     (incf (borrow-epoch ,model))
     (setf (borrow-start ,model) ,start (borrow-first ,model) ,first
           (borrow-second ,model) ,second)
     (unwind-protect (progn ,@body)
       (setf (borrow-start ,model) nil (borrow-first ,model) nil
             (borrow-second ,model) nil))))

(defun checked-location (model token)
  (let ((epoch (ash token -32))
        (start (ash (ldb (byte 32 0) token) -8)) (index (logand token 255)))
    (unless (and (eql epoch (borrow-epoch model))
                 (eql start (borrow-start model))
                 (or (eql index (borrow-first model))
                     (eql index (borrow-second model))))
      (error "Expired or foreign conditional-model location"))
    (values (record-at model start) index)))

(defmethod read-reference ((model conditional-model) location)
  (multiple-value-bind (record index) (checked-location model location)
    (aref (aref record 1) index)))
(defmethod write-reference ((model conditional-model) location value)
  (multiple-value-bind (record index) (checked-location model location)
    (note-model-write model)
    (setf (aref (aref record 1) index) value)))

(defmethod map-object-locations ((model conditional-model) object visitor state)
  (let* ((record (record-at model object)) (start (logand object -8)))
    (dotimes (index (length (aref record 1)))
      (when (eq (aref (aref record 3) index) :strong)
        (with-field-borrow (model start index)
          (visit-location visitor model (borrowed-token model start index) state)))))
  (values))

(defmethod clamsara.conditional-probe:map-conditional-locations
    ((model conditional-model) object visitor state)
  (let* ((record (record-at model object)) (start (logand object -8)))
    (dotimes (index (length (aref record 1)))
      (case (aref (aref record 3) index)
        (:weak
         (with-field-borrow (model start index)
           (clamsara.conditional-probe:visit-weak-location
            visitor model index (borrowed-token model start index) nil state)))
        (:key
         (with-field-borrow (model start index (1+ index))
           (clamsara.conditional-probe:visit-ephemeron-locations
            visitor model index (borrowed-token model start index)
            (borrowed-token model start (1+ index))
            (= 1 (sbit (aref record 4) index)) state))))))
  (values))

(defmethod clamsara.conditional-probe:deactivate-ephemeron
    ((model conditional-model) identity key-location value-location state)
  (declare (ignore state))
  (multiple-value-bind (record key) (checked-location model key-location)
    (multiple-value-bind (other value) (checked-location model value-location)
      (unless (and (eq record other) (= identity key) (= value (1+ key))
                   (eq (aref (aref record 3) key) :key))
        (error "Substituted ephemeron pair"))
      (write-reference model value-location nil)
      (when (eq (deactivation-fault model) :after-value)
        (error "Injected partial ephemeron deactivation"))
      (write-reference model key-location nil)
      (setf (sbit (aref record 4) key) 0)))
  (values))

;;; Explicit ordinary owner operations used by setup, assertions and callbacks.
(defun field-value (model object index) (aref (aref (record-at model object) 1) index))
(defun set-field (model object index value)
  (note-model-write model)
  (setf (aref (aref (record-at model object) 1) index) value))
(defun pair-active-p (model object index)
  (= 1 (sbit (aref (record-at model object) 4) index)))
(defun inject-deactivation-fault (model) (setf (deactivation-fault model) :after-value))

(export '(conditional-model configure-fields field-value set-field pair-active-p
          inject-deactivation-fault))
