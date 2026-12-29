;;;; sbcl --no-sysinit --no-userinit --script paper-rewrite/probe/run.lisp
(let ((directory (make-pathname :name nil :type nil :defaults *load-truename*)))
  (dolist (name '("package" "storage" "tracing" "records" "words" "tests"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") directory))))
(unless (clamsara.probe.tests:run-tests)
  (error "Hosted protocol probe failed"))
