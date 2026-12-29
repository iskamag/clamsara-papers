(defpackage #:clamsara.probe.records
  (:use #:cl #:clamsara.protocol-probe)
  (:export #:record-model #:make-model))
(in-package #:clamsara.probe.records)

;;; A hosted vector-record ABI, deliberately unrelated to the word-arena ABI.
;;; Hash growth and record/vector allocation belong to this simulation adapter;
;;; this client cannot establish allocation-free native copy operations.

(defclass record-model (object-model)
  ((records :initform (make-hash-table :test 'eql))))
(defun make-model () (make-instance 'record-model))
(defmethod model-maximum-alignment ((model record-model)) 16)

(defun record-at (model object)
  (multiple-value-bind (record present)
      (gethash (logand object -8) (slot-value model 'records))
    (unless present (error "Missing vector representation"))
    record))

(defmethod reference-start ((model record-model) value)
  (declare (ignore model))
  (if (and (integerp value) (<= 0 value))
      (values (logand value -8) t) (values nil nil)))
(defmethod rebuild-reference ((model record-model) original new-start)
  (declare (ignore model))
  (logior new-start (logand original 7)))

(defmethod initialize-object ((model record-model) start kind references payload)
  (when (gethash start (slot-value model 'records))
    (error "Vector representation already initialized"))
  (unless (and (< (length references) 256)
               (or (eq kind :node)
                   (and (eq kind :pair) (= (length references) 2) (zerop payload))))
    (error "Invalid record shape"))
  ;; The record itself owns its representation facts; the space owns membership.
  (setf (gethash start (slot-value model 'records))
        (vector kind (coerce references 'vector) (make-array payload :initial-element 73)))
  (logior start (if (eq kind :pair) 0 1)))

(defmethod object-size ((model record-model) object)
  (let ((record (record-at model object)))
    (if (eq (aref record 0) :pair) 16
        (* 8 (ceiling (+ 16 (* 8 (length (aref record 1)))
                           (length (aref record 2))) 8)))))
(defmethod object-alignment ((model record-model) object)
  (if (eq (aref (record-at model object) 0) :pair) 16 8))
(defmethod representation-header-bytes ((model record-model) object)
  ;; Modeled ABI only: the host vector record also has uncharged SBCL headers.
  (if (eq (aref (record-at model object) 0) :pair) 0 16))

(defmethod copy-object ((model record-model) object new-start)
  (let ((record (record-at model object)))
    (when (gethash new-start (slot-value model 'records))
      (error "Overwriting vector representation"))
    (setf (gethash new-start (slot-value model 'records))
          (vector (aref record 0) (copy-seq (aref record 1)) (copy-seq (aref record 2)))))
  (rebuild-reference model object new-start))
(defmethod retire-object ((model record-model) object)
  (unless (remhash (logand object -8) (slot-value model 'records))
    (error "Retiring missing vector representation")))

(defmethod map-object-locations ((model record-model) object visitor state)
  (let ((references (aref (record-at model object) 1)) (start (logand object -8)))
    (dotimes (index (length references))
      ;; Location encoding is private to this client, not a heap object.
      (visit-location visitor model (+ (ash start 8) index) state))))
(defmethod read-reference ((model record-model) location)
  (let ((record (gethash (ash location -8) (slot-value model 'records))))
    (unless record (error "Stale record location"))
    (aref (aref record 1) (logand location 255))))
(defmethod write-reference ((model record-model) location value)
  (note-model-write model)
  (let ((record (gethash (ash location -8) (slot-value model 'records))))
    (unless record (error "Stale record location"))
    (setf (aref (aref record 1) (logand location 255)) value)))
