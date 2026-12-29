;;;; Independent diagnostic: does not load or modify the parent's run.lisp.
(require :asdf)
(defparameter *macro-directory* (uiop:pathname-directory-pathname *load-truename*))
(defparameter *macro-repository*
  (uiop:pathname-parent-directory-pathname
   (uiop:pathname-parent-directory-pathname *macro-directory*)))
(defparameter *macro-snowgrave*
  (merge-pathnames "Snowgrave/" (uiop:pathname-parent-directory-pathname *macro-repository*)))
(asdf:initialize-source-registry
 `(:source-registry (:directory ,*macro-snowgrave*) :ignore-inherited-configuration))
(asdf:initialize-output-translations
 `(:output-translations (t ,(merge-pathnames ".cache/" *macro-directory*))
   :ignore-inherited-configuration))
(asdf:load-system "snowgrave/sbcl")
(load (merge-pathnames "macro-control.lisp" *macro-directory*))

(defun read-macro-controls ()
  (let ((*package* (find-package :clamsara.closure-macro)) (*read-eval* nil) (forms nil))
    (with-open-file (stream (merge-pathnames "macro-control.lisp" *macro-directory*))
      (loop for form = (read stream nil stream) until (eq stream form)
            unless (member (first form) '(defpackage in-package)) do (push form forms)))
    (nreverse forms)))
(defun macro-symbol (name) (find-symbol name :clamsara.closure-macro))
(defun print-macro-result (name forms classes generics entries domains)
  (handler-case
      (let ((unit (snowgrave:close-source-unit
                   (list :forms forms) :unit-name (list :macro-control name)
                   :closed-classes classes :closed-generics generics
                   :universe (append classes '(number symbol t))
                   :entries entries :external-domains domains :external-operations nil)))
        (format t "~A: CLOSED~%" name)
        unit)
    (snowgrave:snowgrave-error (condition)
      (format t "~A: REJECTED type=~S phase=~S feature=~S source=~S~%  ~A~%"
              name (type-of condition) (snowgrave:error-phase condition)
              (snowgrave:error-feature condition) (snowgrave:error-source-key condition)
              (snowgrave:error-detail condition))
      nil)))

(let* ((forms (read-macro-controls))
       (plain (macro-symbol "LOOP-SUM")) (boot (macro-symbol "BOOT-SAMPLER"))
       (sampler (macro-symbol "SAMPLER")) (sample (macro-symbol "SAMPLE")))
  (assert (= 6 (funcall plain 4)))
  (format t "HOST loop-sum(4)=6~%")
  (let ((unit (print-macro-result
               :plain-loop (list (first forms)) nil nil (list plain) (list (list plain '(number))))))
    (when unit (assert (= 6 (funcall (snowgrave:unit-function unit plain) 4)))))
  (dolist (case '(("CAPTURED-LOOP" 24) ("MACROLET-LOOP" 24) ("SHADOWED-LOOP" 303)))
    (destructuring-bind (name expected) case
      (let* ((entry (macro-symbol name))
             (selected (remove-if-not
                        (lambda (form)
                          (or (member (first form) '(defclass defgeneric defmethod))
                              (member (second form) (list boot entry)))) forms)))
        (assert (= expected (funcall entry (funcall boot))))
        (format t "HOST ~A=~D~%" name expected)
        (let ((unit (print-macro-result name selected (list sampler) (list sample)
                                        (list boot entry) (list (list boot nil) (list entry (list sampler))))))
          (when unit
            (assert (= expected (funcall (snowgrave:unit-function unit entry)
                                         (funcall (snowgrave:unit-function unit boot)))))))))))
