;;;; Run from any directory with a clean SBCL process. Base tests are not loaded.
(let* ((here (make-pathname :name nil :type nil :defaults *load-truename*))
       (base (merge-pathnames "../probe/" here)))
  (dolist (name '("package" "storage" "tracing" "records"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") base)))
  (dolist (name '("package" "model" "registry" "actions" "coordinator" "tests"))
    (load (merge-pathnames (make-pathname :name name :type "lisp") here))))
(unless (clamsara.conditional-probe:run-tests)
  (error "Conditional probe failed"))
