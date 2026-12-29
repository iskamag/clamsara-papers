(defpackage #:clamsara.closure-macro (:use #:cl))
(in-package #:clamsara.closure-macro)

;; Original authored macros remain in the closure input. This file is a
;; diagnostic control, not a replacement implementation of the actual driver.
(defun loop-sum (count)
  (loop for index below count sum index))

(defclass sampler () ((bias :initarg :bias :type fixnum)))
(defgeneric sample (sampler index))
(defmethod sample ((sampler sampler) (index number))
  (+ (slot-value sampler 'bias) index))
(defun boot-sampler () (make-instance 'sampler :bias 7))
(defun captured-loop (sampler)
  (let ((operation #'sample))
    (loop for index below 3 sum (funcall operation sampler index))))

;; These distinguish host lexical macro expansion from a symbol-only walk.
(defun macrolet-loop (sampler)
  (macrolet ((measure (index) `(sample sampler ,index)))
    (loop for index below 3 sum (measure index))))
(defun shadowed-loop (sampler)
  (flet ((sample (ignored index) (declare (ignore ignored)) (+ 100 index)))
    (loop for index below 3 sum (sample sampler index))))
