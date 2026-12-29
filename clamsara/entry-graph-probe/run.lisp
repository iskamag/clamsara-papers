;;;; Hosted closure of the unchanged forwarding reader/CLEAR path.
;;;; This is a source/ownership replay, not collector or native admission.
(require :asdf)
(defparameter cl-user::*entry-graph-directory*
  (uiop:pathname-directory-pathname *load-truename*))
(asdf:initialize-source-registry
 `(:source-registry
   (:directory ,(merge-pathnames "../../../Snowgrave/" cl-user::*entry-graph-directory*))
   :ignore-inherited-configuration))
(asdf:initialize-output-translations
 `(:output-translations
   (t ,(merge-pathnames ".cache/" cl-user::*entry-graph-directory*))
   :ignore-inherited-configuration))
(asdf:load-system "snowgrave/sbcl")

(defpackage #:clamsara.entry-graph-probe (:use #:cl))
(in-package #:clamsara.entry-graph-probe)
(defparameter *directory* cl-user::*entry-graph-directory*)
(defparameter *providers* (merge-pathnames "../probe/" *directory*))
(defparameter *snowgrave* (truename (merge-pathnames "../../../Snowgrave/" *directory*)))
(defparameter *clamsara* (truename (merge-pathnames "../../" *directory*)))
(defparameter *artifacts* (merge-pathnames ".artifacts/" *directory*))
(ensure-directories-exist *artifacts*)
(dolist (file '("package.lisp" "storage.lisp" "tracing.lisp" "words.lisp"))
  (load (merge-pathnames file *providers*)))

(defun provider-forms (files predicate)
  (let ((*package* *package*) (*read-eval* nil) (forms nil))
    (dolist (file files)
      (with-open-file (stream file)
        (loop for form = (read stream nil stream) until (eq form stream) do
          (cond ((eq (car form) 'in-package) (setf *package* (find-package (second form))))
                ((eq (car form) 'defpackage) nil)
                ((funcall predicate form) (push form forms))))))
    (nreverse forms)))

(defun actual-slice-forms ()
  (provider-forms
   (mapcar (lambda (file) (merge-pathnames file *providers*))
           '("storage.lisp" "tracing.lisp" "words.lisp"))
   (lambda (form)
     (or (eq (car form) 'defclass)
         (and (member (car form) '(defgeneric defmethod))
              (eq (second form) 'clamsara.protocol-probe:clear-forwarding))))))

(defun fixed-function (unit name)
  (snowgrave:unit-function unit name :bind-configuration t))

(defvar *installations* nil)

;; These forms run only in a new process. They load the runtime system and an
;; ordinary artifact, never the authored classes, original driver or closer.
;; Native scalar contents are opaque in the ABI, so the fresh fixture supplies
;; NIL cells and then seeds the two forwarding arrays before invoking CLEAR.
(defparameter *fresh-runtime-forms*
 '((defun reconstruct-native-bindings (manifest)
     (let ((nodes (getf manifest :nodes)) (objects (make-hash-table :test #'eql)))
       (labels ((object (id)
                  (or (gethash id objects)
                      (let ((row (find id nodes :key (lambda (node) (getf node :id)))))
                        (assert row)
                        (setf (gethash id objects)
                              (ecase (getf row :kind)
                                (:cons (cons nil nil))
                                (:array
                                 ;; The actual ten-resource word fixture uses
                                 ;; general arrays; this is no generic importer.
                                 (assert (eq t (getf row :element-type)))
                                 (let* ((parent (getf row :backing))
                                        (options
                                          (append (list :element-type t
                                                        :adjustable (getf row :adjustable))
                                                  (when (getf row :has-fill-pointer)
                                                    (list :fill-pointer (getf row :fill-pointer)))
                                                  (if parent
                                                      (list :displaced-to (object parent)
                                                            :displaced-index-offset (getf row :offset))
                                                      (list :initial-element nil)))))
                                   (apply #'make-array (getf row :dimensions) options)))))))))
         ;; Allocate before filling so repeated edges and data cycles survive.
         (dolist (row nodes) (object (getf row :id)))
         (dolist (row nodes)
           (let ((value (object (getf row :id))))
             (dolist (link (getf row :links))
               (let ((target (object (second link))))
                 (if (eq (getf row :kind) :cons)
                     (ecase (first link) (:car (setf (car value) target))
                                        (:cdr (setf (cdr value) target)))
                     (setf (row-major-aref value (first link)) target))))))
         (let ((resources (getf manifest :resources)))
           (assert (= 10 (length resources)))
           (mapcar (lambda (resource) (list (getf resource :key) (object (getf resource :node))))
                   resources)))))
   (defun installed-function (metadata name)
     (let* ((entry (find name (getf metadata :entries) :test #'string=
                         :key (lambda (row) (symbol-name (getf row :name)))))
            (key (getf entry :bound-code-key)))
       (assert (and key (null (getf entry :bound-lambda-list))))
       (fdefinition (or (find-symbol (second key) (first key)) (error "Missing bound entry")))))
   (let* ((directory (uiop:pathname-directory-pathname *load-truename*))
          (source (merge-pathnames "unit.lisp" directory))
          (mode (first (uiop:command-line-arguments))))
     ;; Compilation prepares artifact symbol packages but installs no cells.
     (multiple-value-bind (fasl warnings failure)
         (compile-file source :output-file (merge-pathnames "unit.fasl" directory))
       (declare (ignore warnings))
       (assert (not failure))
       (let* ((metadata (with-open-file (stream (merge-pathnames "metadata.sexp" directory)) (read stream)))
              (identity (getf metadata :identity))
              (manifest (getf (getf metadata :configuration) :native-manifest))
              (bindings (reconstruct-native-bindings manifest))
              (keys (second (assoc :keys bindings))) (values (second (assoc :values bindings))))
         (assert (and keys values))
         (fill keys 99) (fill values 99)
         (snowgrave:with-native-bindings (identity bindings)
           (load (if (string= mode "source") source fasl)))
         (let ((links (installed-function metadata "ENTRY-GRAPH-LINKS"))
               (aliases (installed-function metadata "ENTRY-GRAPH-ALIASES"))
               (clear (installed-function metadata "ENTRY-GRAPH-CLEAR")))
           (assert (funcall links)) (assert (funcall aliases))
           (assert (zerop (funcall clear)))
           (assert (and (every #'null keys) (every #'null values)))
           (assert (zerop (funcall clear)))
           (assert (funcall links)) (assert (funcall aliases)))
         (dolist (layout (getf metadata :record-layouts))
           (assert (not (find-class (getf layout :class) nil))))
         (dolist (entry (getf metadata :entries))
           (assert (not (fboundp (getf entry :name)))))
         (let* ((package (find-package "SNOWGRAVE.SBCL"))
                (closer (and package (find-symbol "CLOSE-SOURCE" package))))
           (assert (not (and closer (fboundp closer)))))
         (format t "Fresh runtime ~A: ten native bindings, reader chain, cycle, aliases and repeated CLEAR passed.~%" mode))))))

(defun fresh-replay (unit)
  (with-open-file (stream (merge-pathnames "unit.lisp" *artifacts*) :direction :output :if-exists :supersede)
    (snowgrave:write-unit-source unit stream))
  (with-open-file (stream (merge-pathnames "metadata.sexp" *artifacts*) :direction :output :if-exists :supersede)
    (snowgrave:write-unit-metadata unit stream))
  (let ((driver (merge-pathnames "fresh-runtime.lisp" *artifacts*)))
    (with-open-file (stream driver :direction :output :if-exists :supersede)
      (dolist (form `((require :asdf)
                     (asdf:initialize-source-registry
                      '(:source-registry (:directory ,*snowgrave*) :ignore-inherited-configuration))
                     (asdf:initialize-output-translations
                      '(:output-translations (t ,(merge-pathnames ".cache/fresh/" *directory*))
                        :ignore-inherited-configuration))
                     (asdf:load-system "snowgrave")
                     (defpackage #:clamsara.entry-graph-probe (:use #:cl))
                     ,@*fresh-runtime-forms*))
        (write form :stream stream :readably t :circle t) (terpri stream)))
    (dolist (mode '("source" "fasl"))
      (let ((log (merge-pathnames (format nil "fresh-~A.log" mode) *artifacts*)))
        (uiop:run-program
         (list "sbcl" "--noinform" "--no-sysinit" "--no-userinit"
               "--disable-debugger" "--script" (namestring driver) mode)
         :output log :if-output-exists :supersede :error-output :output)
        (assert (search "ten native bindings, reader chain, cycle, aliases and repeated CLEAR passed."
                        (uiop:read-file-string log)))
        (format t "Fresh runtime-only ~A replay passed.~%" mode)))))

(defun source-receipt (root files)
  (list :revision (string-trim '(#\Newline #\Return)
                              (uiop:run-program (list "git" "-C" (namestring root) "rev-parse" "HEAD") :output :string))
        :status (uiop:run-program (list "git" "-C" (namestring root) "status" "--short") :output :string)
        :sha256 (mapcar (lambda (file)
                          (list file (string-trim '(#\Newline #\Return)
                                      (uiop:run-program (list "sha256sum" (namestring (merge-pathnames file root)))
                                                        :output :string)))) files)))

(defun write-receipt (name outcomes)
  (with-open-file (stream (merge-pathnames name *artifacts*) :direction :output :if-exists :supersede)
    (write (list :time (get-universal-time) :implementation (lisp-implementation-version) :outcomes outcomes
                 :clamsara (source-receipt *clamsara*
                            '("paper-rewrite/probe/package.lisp" "paper-rewrite/probe/storage.lisp"
                              "paper-rewrite/probe/tracing.lisp" "paper-rewrite/probe/words.lisp"
                              "paper-rewrite/probe/records.lisp" "paper-rewrite/closure-probe/driver-entry.lisp"
                              "paper-rewrite/entry-graph-probe/run.lisp" "paper-rewrite/entry-graph-probe/next-driver.lisp"))
                 :snowgrave (source-receipt *snowgrave*
                             '("snowgrave.asd" "src/package.lisp" "src/conditions.lisp" "src/source.lisp" "src/source-analysis.lisp"
                               "src/runtime.lisp" "src/native-bindings.lisp" "src/unit.lisp" "src/mezzano-materializer.lisp"
                               "src/sbcl-adapter.lisp" "src/sbcl-configuration.lisp" "src/sbcl-initialization.lisp"
                               "src/sbcl-relational.lisp")))
           :stream stream :readably t :pretty t)))

(in-package #:clamsara.protocol-probe)
(defparameter clamsara.entry-graph-probe::*entry-forms*
 '((defun entry-graph-clear (liveness choice)
     (declare (ignore liveness))
     (clear-forwarding (copy-forwarding (choice-action choice))))
   (defun entry-graph-links (liveness choice)
     (and (eq liveness (choice-liveness choice))
          (eq (choice-source choice) (action-source (choice-action choice)))
          (eq (choice-model choice) (action-model (choice-action choice)))
          (eq choice (slot-value (choice-source choice) 'held))))
   (defun entry-graph-aliases (liveness choice keys values)
     (declare (ignore liveness))
     (let ((fact (copy-forwarding (choice-action choice))))
       (and (eq keys (slot-value fact 'keys)) (eq values (slot-value fact 'values)))))))

(let* ((model (clamsara.probe.words:make-model)) (source (make-space 0 1024 8))
       (source-allocator (make-instance 'first-fit-allocator :space source))
       (object (allocate-in-space source-allocator model :pair '(nil nil)))
       (roots (make-roots (list object object))) (destination (make-space 4096 12288 8))
       (allocator (make-instance 'monotonic-allocator :space destination)) (fact (make-forwarding 8))
       (action (make-instance 'copying-action :source source :model model :allocator allocator :forwarding fact))
       (liveness (make-instance 'precise-liveness))
       (choice (make-choice :source source :model model :entries roots :liveness liveness :action action))
       (keys (slot-value fact 'keys)) (values (slot-value fact 'values)) (installed-p nil))
  (acquire-domain action choice) (prepare-action action choice) (record-forwarding fact 0 4096)
  (unwind-protect
       (let* ((forms (append (clamsara.entry-graph-probe::actual-slice-forms)
                             clamsara.entry-graph-probe::*entry-forms*))
              (classes (loop for form in forms when (eq (car form) 'defclass) collect (second form)))
              (pair (list (list 'eql liveness) (list 'eql choice)))
              (imports
                (append (list (list :keys keys) (list :values values) (list :root-values (root-values roots))
                              (list :words (slot-value model 'clamsara.probe.words::words)))
                        (loop for space in (list source destination) for prefix in '(:source :destination) append
                          (loop for slot in '(starts extents objects)
                                collect (list (list prefix (symbol-name slot)) (slot-value space slot))))))
              (unit (snowgrave:close-source-unit
                     (list :forms forms) :unit-name '(:clamsara-entry-graph-probe)
                     :closed-classes classes
                     :closed-generics '(clear-forwarding choice-action copy-forwarding choice-liveness
                                        choice-source action-source choice-model action-model)
                     :universe (append classes '(number symbol vector list cons function t))
                     :entries '(entry-graph-clear entry-graph-links entry-graph-aliases)
                     :external-domains
                     (list (list 'entry-graph-clear pair) (list 'entry-graph-links pair)
                           (list 'entry-graph-aliases (append pair (list (list 'eql keys) (list 'eql values)))))
                     :native-bindings imports)))
         ;; CLOSE success transfers authority, even if a later assertion fails.
         (setf installed-p t)
         (push (list unit imports) clamsara.entry-graph-probe::*installations*)
         (assert (handler-case (progn (snowgrave:unit-function unit 'entry-graph-clear) nil) (error () t)))
         (assert (funcall (clamsara.entry-graph-probe::fixed-function unit 'entry-graph-links)))
         (assert (funcall (clamsara.entry-graph-probe::fixed-function unit 'entry-graph-aliases)))
         (assert (zerop (funcall (clamsara.entry-graph-probe::fixed-function unit 'entry-graph-clear))))
         (assert (and (every #'null keys) (every #'null values)))
         (assert (zerop (funcall (clamsara.entry-graph-probe::fixed-function unit 'entry-graph-clear))))
         (assert (funcall (clamsara.entry-graph-probe::fixed-function unit 'entry-graph-links)))
         (assert (and (eq choice (slot-value source 'held)) (eq choice (slot-value destination 'held))))
         (clamsara.entry-graph-probe::fresh-replay unit)
         (clamsara.entry-graph-probe::write-receipt
          "receipt.sexp" '(:hosted-clear-cycle-alias :passed :raw-route-refused :passed
                           :fresh-source :passed :fresh-fasl :passed))
         (format t "Hosted original reader/CLEAR, aliases, cycle, raw-route refusal and retained custody passed.~%"))
    (unless installed-p
      (assert (and (= 0 (aref keys 0)) (= 4096 (aref values 0))
                   (eq choice (slot-value source 'held)) (eq choice (slot-value destination 'held))))
      (release-domain action choice))))
