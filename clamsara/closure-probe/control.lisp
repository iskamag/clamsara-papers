(defpackage #:clamsara.closure-control (:use #:cl))
(in-package #:clamsara.closure-control)

;; Adapter control only. The actual driver cohort is read from probe/ files.
(defclass counter () ((count :initarg :count :type (unsigned-byte 32))))
(defclass doubled-counter (counter) ())
(defgeneric account (counter amount))
(defmethod account ((counter counter) amount)
  (incf (slot-value counter 'count) amount))
(defmethod account :around ((counter doubled-counter) amount)
  (* 2 (call-next-method)))
(defun boot-control () (make-instance 'doubled-counter :count 3))
(defun run-control (counter) (account counter 4))
