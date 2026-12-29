(let* ((directory (make-pathname :name nil :type nil :defaults *load-truename*))
       (base (merge-pathnames #p"../probe/" directory)))
  (load (merge-pathnames #p"run.lisp" base))
  (dolist (name '("header-client" "providers" "tests"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") directory))))

(unless (clamsara.probe.metadata.tests:run-tests)
  (error "Hosted metadata provider probe failed"))
