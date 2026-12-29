(defpackage #:clamsara.closure-combination (:use #:cl))
(in-package #:clamsara.closure-combination)

;; This is an authored ordinary MOP combination, not a phase interpreter.
(define-method-combination observe-then-run ()
  ((observations (observe) :order :most-specific-last)
   (primaries () :required t))
  (unless (= (length primaries) 1)
    (error "Exactly one primary operation is required"))
  `(progn
     ,@(mapcar (lambda (method) `(call-method ,method)) observations)
     (call-method ,(first primaries))))

(defclass observer () ((count :initarg :count :type (unsigned-byte 32))))
(defgeneric apply-rule (observer) (:method-combination observe-then-run))
(defmethod apply-rule observe ((observer observer))
  (incf (slot-value observer 'count)))
(defmethod apply-rule ((observer observer))
  (slot-value observer 'count))
(defun boot-combination () (make-instance 'observer :count 3))
(defun run-combination (observer) (apply-rule observer))
