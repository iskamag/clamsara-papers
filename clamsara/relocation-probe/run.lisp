;;;; sbcl --no-sysinit --no-userinit --script paper-rewrite/relocation-probe/run.lisp
(let* ((directory (make-pathname :name nil :type nil :defaults *load-truename*))
       (base (merge-pathnames "../probe/" directory)))
  (dolist (name '("package" "storage" "tracing" "records" "words"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") base)))
  (dolist (name '("protocol" "relocation" "tests"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") directory))))
(unless (clamsara.relocation-probe:run-tests) (error "Relocation replay failed"))
