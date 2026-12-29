;;; sbcl --script paper-rewrite/allocation-probe/run.lisp
(let* ((directory (make-pathname :name nil :type nil :defaults *load-truename*))
       (base (merge-pathnames "../probe/" directory)))
  (dolist (name '("package" "storage" "records" "words"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") base)))
  (dolist (name '("protocol" "storage" "clients" "tests"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") directory))))
(unless (clamsara.allocation-probe:run-tests) (error "Allocation replay failed"))
