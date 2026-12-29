(defpackage #:clamsara.probe.words
  (:use #:cl #:clamsara.protocol-probe)
  (:export #:word-model #:make-model))
(in-package #:clamsara.probe.words)

;;; A fixed backing word arena, with headerless pairs and variable-sized nodes.
;;; Pair/type distinction lives in the reference encoding, not a per-start kind
;;; table. Node words 0/1 contain payload-byte and reference counts. This is a
;;; general Lisp word vector simulation, not a native unboxed memory claim.

(defclass word-model (object-model)
  ((words :initarg :words)))
(defun make-model (&optional (bytes 32768))
  (make-instance 'word-model :words (make-array (/ bytes 8) :initial-element nil)))
(defmethod model-maximum-alignment ((model word-model)) 16)
(defun word-at (model address)
  (aref (slot-value model 'words) (/ address 8)))
(defun (setf word-at) (value model address)
  (setf (aref (slot-value model 'words) (/ address 8)) value))
(defun pair-reference-p (object) (zerop (logand object 7)))

(defmethod reference-start ((model word-model) value)
  (declare (ignore model))
  (if (and (integerp value) (<= 0 value))
      (values (logand value -8) t) (values nil nil)))
(defmethod rebuild-reference ((model word-model) original new-start)
  (declare (ignore model))
  (logior new-start (logand original 7)))

(defmethod initialize-object ((model word-model) start kind references payload)
  (unless (or (eq kind :node)
              (and (eq kind :pair) (= (length references) 2) (zerop payload)))
    (error "Invalid word-object shape"))
  (let ((offset (if (eq kind :pair) 0 16)))
    (when (eq kind :node)
      (setf (word-at model start) payload
            (word-at model (+ start 8)) (length references)))
    (loop for reference in references for index from 0
          do (setf (word-at model (+ start offset (* 8 index))) reference))
    (loop for address from (+ start offset (* 8 (length references)))
          below (* 8 (ceiling (+ start offset (* 8 (length references)) payload) 8))
          by 8 do (setf (word-at model address) :scalar)))
  (logior start (if (eq kind :pair) 0 1)))

(defmethod object-size ((model word-model) object)
  (let ((start (logand object -8)))
    (if (pair-reference-p object) 16
        (* 8 (ceiling (+ 16 (* 8 (word-at model (+ start 8)))
                           (word-at model start)) 8)))))
(defmethod object-alignment ((model word-model) object)
  (declare (ignore model))
  (if (pair-reference-p object) 16 8))
(defmethod representation-header-bytes ((model word-model) object)
  (declare (ignore model))
  (if (pair-reference-p object) 0 16))
(defmethod copy-object ((model word-model) object new-start)
  (let ((start (logand object -8)) (size (object-size model object)))
    (loop for offset below size by 8
          do (setf (word-at model (+ new-start offset)) (word-at model (+ start offset)))))
  (rebuild-reference model object new-start))
(defmethod retire-object ((model word-model) object)
  (let ((start (logand object -8)) (size (object-size model object)))
    (loop for offset below size by 8
          do (setf (word-at model (+ start offset)) nil))))

(defmethod map-object-locations ((model word-model) object visitor state)
  (let* ((start (logand object -8)) (pairp (pair-reference-p object))
         (count (if pairp 2 (word-at model (+ start 8))))
         (offset (if pairp 0 16)))
    (dotimes (index count)
      (visit-location visitor model (+ start offset (* 8 index)) state))))
(defmethod read-reference ((model word-model) location)
  (word-at model location))
(defmethod write-reference ((model word-model) location value)
  (note-model-write model)
  (setf (word-at model location) value))
