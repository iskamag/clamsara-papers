(in-package #:clamsara.protocol-probe)

;;; HOSTED PROTOCOL PROBE. The storage below is explicit, bounded probe backing;
;;; neither its layout nor SBCL's CLOS implementation is a native admission.

(defclass component () ())

(defun cold-component-graph (root)
  "Use finalized effective slot types to find dependency sharing and cycles.
Only slots declared as COMPONENT subtypes are dependency edges. This is a cold
MOP operation; retention and scanning never reflect on another owner's slots."
  (let ((states (make-hash-table :test 'eq)) (components nil))
    (labels ((visit (object)
               (case (gethash object states)
                 (:active (error "Cyclic component dependency"))
                 (:done nil)
                 (otherwise
                  (setf (gethash object states) :active)
                  (let ((class (class-of object)))
                    (sb-mop:finalize-inheritance class)
                    (dolist (slot (sb-mop:class-slots class))
                      (when (subtypep (sb-mop:slot-definition-type slot) 'component)
                        (let ((name (sb-mop:slot-definition-name slot)))
                          (unless (slot-boundp object name)
                            (error "Unbound component dependency ~S" name))
                          (let ((child (slot-value object name)))
                            (unless (typep child 'component)
                              (error "Invalid component dependency ~S" name))
                            (visit child))))))
                  (push object components)
                  (setf (gethash object states) :done)))))
      (visit root))
    components))

(defclass object-model (component)
  ((writes :initform 0 :reader model-write-count)
   (read-only :initform nil :accessor model-read-only-p)))

(defun note-model-write (model)
  (when (model-read-only-p model) (error "Object fields are read-only"))
  (incf (slot-value model 'writes)))

(defgeneric reference-start (model value)) ; START, REFERENCE-P
(defgeneric rebuild-reference (model original new-start))
(defgeneric object-size (model object))
(defgeneric object-alignment (model object))
(defgeneric model-maximum-alignment (model))
(defgeneric representation-header-bytes (model object))
(defgeneric initialize-object (model start kind references payload-bytes))
(defgeneric copy-object (model object new-start)) ; initialized encoded reference
(defgeneric retire-object (model object))
(defgeneric map-object-locations (model object visitor state))
(defgeneric read-reference (owner location))
(defgeneric write-reference (owner location value))
(defgeneric visit-location (visitor owner location state))

(defclass allocated-space (component)
  ((base :initarg :base :reader space-base)
   (limit :initarg :limit :reader space-limit)
   (starts :initarg :starts)
   (extents :initarg :extents)
   (objects :initarg :objects)
   (count :initform 0 :reader space-count)
   (held :initform nil)))

(defun make-space (base limit object-capacity)
  (assert (and (<= 0 base) (< base limit) (zerop (mod base 8))
               (zerop (mod limit 8)) (plusp object-capacity)))
  (make-instance 'allocated-space :base base :limit limit
                 :starts (make-array object-capacity :initial-element nil)
                 :extents (make-array object-capacity :initial-element 0)
                 :objects (make-array object-capacity :initial-element nil)))

(defun space-capacity (space) (length (slot-value space 'starts)))
(defun space-held-p (space) (not (null (slot-value space 'held))))
(defun acquire-space (space owner)
  (when (space-held-p space) (error "Space already held"))
  (setf (slot-value space 'held) owner))
(defun release-space (space owner)
  (unless (eq (slot-value space 'held) owner) (error "Wrong space owner"))
  (setf (slot-value space 'held) nil))
(defun require-space-owner (space owner)
  (unless (eq (slot-value space 'held) owner)
    (error "Operation lacks current space authority")))

(defun allocation-index (space start)
  (position start (slot-value space 'starts) :test #'eql))

(defun space-allocated-p (space start)
  (not (null (allocation-index space start))))

(defun space-object-at (space start)
  (let ((index (allocation-index space start)))
    (if index (values (aref (slot-value space 'objects) index) t)
        (values nil nil))))

(defun space-extent-at (space start)
  (let ((index (allocation-index space start)))
    (unless index (error "Unknown allocation ~D" start))
    (aref (slot-value space 'extents) index)))

(defun space-reservation-bound (space per-object-padding)
  (loop for start across (slot-value space 'starts)
        for extent across (slot-value space 'extents)
        when start sum (+ extent per-object-padding)))

(defun space-overlap-p (space start size)
  (loop for existing across (slot-value space 'starts)
        for extent across (slot-value space 'extents)
        thereis (and existing (< start (+ existing extent))
                     (< existing (+ start size)))))

(defun publish-allocation (space start size object &optional owner)
  (require-space-owner space owner)
  (unless (and (<= (space-base space) start) (plusp size)
               (<= (+ start size) (space-limit space))
               (not (space-overlap-p space start size)))
    (error "Invalid allocation publication"))
  (let ((index (position nil (slot-value space 'starts))))
    (unless index (error "Allocation authority exhausted"))
    (setf (aref (slot-value space 'starts) index) start
          (aref (slot-value space 'extents) index) size
          (aref (slot-value space 'objects) index) object)
    (incf (slot-value space 'count)))
  object)

(defun release-allocation (space start &optional owner)
  (require-space-owner space owner)
  (let ((index (allocation-index space start)))
    (unless index (error "Releasing an absent allocation"))
    (setf (aref (slot-value space 'starts) index) nil
          (aref (slot-value space 'extents) index) 0
          (aref (slot-value space 'objects) index) nil)
    (decf (slot-value space 'count))))

(defgeneric visit-allocation (visitor space start extent object state))

(defun map-allocations (space visitor state)
  "Removal of the current allocation is permitted; slot iteration stays valid."
  (dotimes (index (space-capacity space))
    (let ((start (aref (slot-value space 'starts) index)))
      (when start
        (visit-allocation visitor space start
                          (aref (slot-value space 'extents) index)
                          (aref (slot-value space 'objects) index) state)))))

(defclass allocator (component)
  ((space :initarg :space :type allocated-space :reader allocator-space)))
(defclass monotonic-allocator (allocator)
  ((cursor :initarg :cursor)
   (minimum-alignment :initarg :minimum-alignment :initform 8)))
(defclass padded-allocator (monotonic-allocator) ())
(defclass first-fit-allocator (allocator) ())

(defmethod initialize-instance :after ((a monotonic-allocator) &key)
  (unless (and (integerp (slot-value a 'minimum-alignment))
               (plusp (slot-value a 'minimum-alignment))
               (zerop (logand (slot-value a 'minimum-alignment)
                              (1- (slot-value a 'minimum-alignment)))))
    (error "Allocator alignment must be a positive power of two"))
  (unless (slot-boundp a 'cursor)
    (setf (slot-value a 'cursor) (space-base (allocator-space a)))))
(defmethod initialize-instance :after ((a padded-allocator) &key)
  (setf (slot-value a 'minimum-alignment) 64))

(defun align-up (value alignment) (* alignment (ceiling value alignment)))
(defgeneric reserve-extent (allocator size alignment &optional owner))
(defgeneric frontier-capable-p (allocator))
(defgeneric frontier-origin (allocator))
(defgeneric frontier-next (allocator cursor)) ; OBJECT, NEXT-CURSOR, PRESENT-P
(defgeneric copy-demand-bound (allocator space model))
(defgeneric reset-empty-allocator (allocator))
(defgeneric allocator-remaining-bytes (allocator))

(defmethod reserve-extent ((a monotonic-allocator) size alignment &optional owner)
  (require-space-owner (allocator-space a) owner)
  (let ((start (align-up (slot-value a 'cursor)
                         (max alignment (slot-value a 'minimum-alignment)))))
    (unless (<= (+ start size) (space-limit (allocator-space a)))
      (error "Destination exhausted after admission"))
    (setf (slot-value a 'cursor) (+ start size))
    start))

(defmethod reserve-extent ((a first-fit-allocator) size alignment &optional owner)
  (require-space-owner (allocator-space a) owner)
  (let ((space (allocator-space a)))
    (loop for start from (align-up (space-base space) alignment)
          to (- (space-limit space) size) by alignment
          unless (space-overlap-p space start size) return start
          finally (error "Mutator allocation exhausted"))))

(defmethod frontier-capable-p ((a allocator)) nil)
(defmethod frontier-capable-p ((a monotonic-allocator)) t)
(defmethod frontier-origin ((a monotonic-allocator))
  (space-base (allocator-space a)))
(defmethod frontier-next ((a monotonic-allocator) cursor)
  ;; Padding is skipped by querying authoritative initialized starts. No object
  ;; queue or allocation-order list is hidden behind this operation.
  (let ((space (allocator-space a)))
    (loop for start from (align-up cursor 8) below (slot-value a 'cursor) by 8
          do (multiple-value-bind (object present) (space-object-at space start)
               (when present
                 (return (values object (+ start (space-extent-at space start)) t))))
          finally (return (values nil cursor nil)))))

(defmethod copy-demand-bound ((a monotonic-allocator) source model)
  ;; Size plus worst-case padding per allocation is order independent. The
  ;; component does not read another allocator's cursor or client headers.
  (space-reservation-bound source
                           (1- (max (slot-value a 'minimum-alignment)
                                    (model-maximum-alignment model)))))

(defmethod allocator-remaining-bytes ((a monotonic-allocator))
  (- (space-limit (allocator-space a)) (slot-value a 'cursor)))

(defmethod reset-empty-allocator ((a monotonic-allocator))
  (unless (zerop (space-count (allocator-space a)))
    (error "Reset requires an empty space"))
  (setf (slot-value a 'cursor) (space-base (allocator-space a))))

(defclass root-set (component)
  ((values :initarg :values :reader root-values)
   (writable :initarg :writable :reader roots-writable-p)
   (writes :initform 0 :reader root-write-count)))
(defun make-roots (values &key (writable t))
  (make-instance 'root-set :values (coerce values 'vector) :writable writable))
(defmethod read-reference ((roots root-set) location)
  (aref (root-values roots) location))
(defmethod write-reference ((roots root-set) location value)
  (unless (roots-writable-p roots) (error "Read-only root write"))
  (incf (slot-value roots 'writes))
  (setf (aref (root-values roots) location) value))

(defun allocate-in-space (allocator model kind references &optional (payload 0))
  "Setup/mutator helper, not a claimed admitted allocation protocol.
Shapes have at most 16-byte alignment in these two clients."
  (let* ((size (if (eq kind :pair) 16
                   (align-up (+ 16 (* 8 (length references)) payload) 8)))
         (alignment (if (eq kind :pair) 16 8))
         (start (reserve-extent allocator size alignment))
         (object (initialize-object model start kind references payload)))
    (assert (= size (object-size model object)))
    (publish-allocation (allocator-space allocator) start size object)))
