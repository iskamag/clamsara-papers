;;;; A diagnostic attempt, not a native target or whole-framework admission.
(require :asdf)

(defparameter *closure-probe-directory*
  (uiop:pathname-directory-pathname *load-truename*))
(defparameter *closure-paper-directory*
  (uiop:pathname-parent-directory-pathname *closure-probe-directory*))
(defparameter *closure-repository*
  (uiop:pathname-parent-directory-pathname *closure-paper-directory*))
(defparameter *closure-snowgrave*
  (merge-pathnames "Snowgrave/"
                   (uiop:pathname-parent-directory-pathname *closure-repository*)))
(defparameter *closure-artifacts*
  (merge-pathnames ".artifacts/" *closure-probe-directory*))

(asdf:initialize-source-registry
 `(:source-registry (:directory ,*closure-snowgrave*) :ignore-inherited-configuration))
(asdf:initialize-output-translations
 `(:output-translations (t ,(merge-pathnames ".cache/" *closure-probe-directory*))
   :ignore-inherited-configuration))
(asdf:load-system "snowgrave/sbcl")
(ensure-directories-exist (merge-pathnames "receipt.sexp" *closure-artifacts*))

(defun closure-read-forms (files)
  "Read original definitions without expanding or rewriting their bodies."
  (let ((*read-eval* nil) (*package* *package*) (forms nil))
    (dolist (file files)
      (with-open-file (stream file)
        (loop for form = (read stream nil stream)
              until (eq form stream)
              do (cond ((and (consp form) (eq (car form) 'in-package))
                        (setf *package* (find-package (second form))))
                       ((and (consp form) (eq (car form) 'defpackage)) nil)
                       (t (push form forms))))))
    (nreverse forms)))

(defun closure-symbol (name package) (find-symbol name package))

(defun closure-generics (forms)
  (let ((generics
          (remove-duplicates
           (append
            (loop for form in forms when (member (car form) '(defgeneric defmethod))
                  collect (second form))
            (loop for form in forms when (eq (car form) 'defclass) append
              (loop for slot in (fourth form) when (consp slot) append
                (loop for (option value) on (cdr slot) by #'cddr
                      when (member option '(:reader :writer :accessor)) collect value
                      when (eq option :accessor) collect (list 'setf value)))))
           :test #'equal)))
    ;; Snowgrave's construction contract closes this protocol pair together,
    ;; including its owned standard primaries, even with only an authored
    ;; INITIALIZE-INSTANCE :AFTER method. This completes the declaration;
    ;; neither operation is admitted as an external open generic.
    (when (intersection generics '(initialize-instance shared-initialize))
      (dolist (name '(initialize-instance shared-initialize))
        (unless (member name generics) (setf generics (append generics (list name))))))
    generics))

(defun closure-attempt (identity forms entries domains &key external-operations)
  (handler-case
      (let* ((classes (loop for form in forms when (eq (car form) 'defclass)
                            collect (second form)))
             (unit (snowgrave:close-source-unit
                    (list :forms forms) :unit-name identity
                    :closed-classes classes :closed-generics (closure-generics forms)
                    :universe (append classes '(number symbol vector cons function t))
                    :entries entries :external-domains domains
                    :external-operations external-operations)))
        (list :status :closed :unit unit :identity identity))
    (snowgrave:snowgrave-error (condition)
      (list :status :rejected :identity identity
            :condition (type-of condition)
            :feature (snowgrave:error-feature condition)
            :source-key (snowgrave:error-source-key condition)
            :failed-definition
            (let* ((key (snowgrave:error-source-key condition))
                   (index (and (listp key) (second key))))
              (when (and (integerp index) (<= 1 index (length forms)))
                (subseq (nth (1- index) forms) 0 2)))
            :description (princ-to-string condition)))))

(defun closure-print-result (name result)
  (format t "~A: ~A~@[ / ~S~]~%" name (getf result :status) (getf result :feature)))

(defun closure-replay-artifact (unit stem boot entry expected)
  "Execute emitted source in a fresh runtime-only process, without fixture CLOS."
  (let ((source (merge-pathnames (format nil "~A-artifact.lisp" stem) *closure-artifacts*))
        (metadata (merge-pathnames (format nil "~A-metadata.sexp" stem) *closure-artifacts*)))
    (with-open-file (stream source :direction :output :if-exists :supersede)
      (snowgrave:write-unit-source unit stream))
    (with-open-file (stream metadata :direction :output :if-exists :supersede)
      (snowgrave:write-unit-metadata unit stream))
    (let ((output
            (uiop:run-program
             (list "sbcl" "--noinform" "--no-sysinit" "--no-userinit" "--script"
                   (namestring (merge-pathnames "fresh.lisp" *closure-probe-directory*))
                   (namestring source) (namestring metadata) boot entry (write-to-string expected))
             :output :string :error-output :output)))
      (unless (search "FRESH ARTIFACT OBSERVATION VERIFIED" output)
        (error "Fresh artifact did not verify: ~A" output))
      :verified)))

(let* ((control-file (merge-pathnames "control.lisp" *closure-probe-directory*))
       (combination-file (merge-pathnames "combination.lisp" *closure-probe-directory*))
       (driver-file (merge-pathnames "driver-entry.lisp" *closure-probe-directory*))
       (probe-directory (merge-pathnames "probe/" *closure-paper-directory*))
       (implementation-files
         (mapcar (lambda (name) (merge-pathnames name probe-directory))
                 '("storage.lisp" "tracing.lisp" "records.lisp" "words.lisp")))
       (receipts nil))
  (format t "SNOWGRAVE SOURCE-CLOSURE ATTEMPT; hosted semantic boundary only~%")
  (load control-file)
  (let* ((boot (closure-symbol "BOOT-CONTROL" :clamsara.closure-control))
         (entry (closure-symbol "RUN-CONTROL" :clamsara.closure-control))
         (counter (closure-symbol "COUNTER" :clamsara.closure-control))
         (result (closure-attempt '(:clamsara-standard-control)
                                  (closure-read-forms (list control-file))
                                  (list boot entry) (list (list boot nil) (list entry (list counter))))))
    (unless (eq :closed (getf result :status)) (error "Adapter control rejected: ~S" result))
    (let* ((unit (getf result :unit))
           (ordinary (funcall entry (funcall boot)))
           (closed (funcall (snowgrave:unit-function unit entry)
                            (funcall (snowgrave:unit-function unit boot)))))
      (assert (= ordinary closed 14))
      (setf (getf result :observation) ordinary)
      (setf (getf result :fresh-execution)
            (closure-replay-artifact unit "control" "BOOT-CONTROL" "RUN-CONTROL" 14)))
    (remf result :unit)
    (closure-print-result "standard combination control" result)
    (push result receipts))

  (load combination-file)
  (let* ((boot (closure-symbol "BOOT-COMBINATION" :clamsara.closure-combination))
         (entry (closure-symbol "RUN-COMBINATION" :clamsara.closure-combination))
         (observer (closure-symbol "OBSERVER" :clamsara.closure-combination))
         (all-forms (closure-read-forms (list combination-file)))
         ;; Source-owned combinations must close from their complete authored
         ;; definition. Ambient registration alone must not supply provenance.
         (definition-result
           (closure-attempt '(:clamsara-custom-combination-source) all-forms
                            (list boot entry) (list (list boot nil) (list entry (list observer)))))
         (materialization-result
           (closure-attempt '(:clamsara-custom-combination-materialization)
                            (remove-if (lambda (form) (eq (car form) 'define-method-combination)) all-forms)
                            (list boot entry) (list (list boot nil) (list entry (list observer))))))
    (assert (= 4 (funcall entry (funcall boot))))
    (assert (eq :closed (getf definition-result :status)))
    (assert (and (eq :rejected (getf materialization-result :status))
                 (eq :method-combination-provenance
                     (getf materialization-result :feature))))
    (dolist (result (list definition-result materialization-result))
      (when (eq :closed (getf result :status))
        (let ((unit (getf result :unit)))
          (assert (= 4 (funcall (snowgrave:unit-function unit entry)
                                (funcall (snowgrave:unit-function unit boot)))))
          (setf (getf result :observation) 4
                (getf result :fresh-execution)
                (closure-replay-artifact unit "combination" "BOOT-COMBINATION" "RUN-COMBINATION" 4))))
      (remf result :unit)
      (closure-print-result "custom combination" result)
      (push result receipts)))

  (load (merge-pathnames "package.lisp" probe-directory))
  (dolist (file implementation-files) (load file))
  (load driver-file)
  (let* ((all-forms (closure-read-forms (append implementation-files (list driver-file))))
         (excluded-functions
           (mapcar (lambda (name) (closure-symbol name :clamsara.protocol-probe))
                   '("COLD-COMPONENT-GRAPH" "MAKE-CHOICE" "ALLOCATE-IN-SPACE"
                     "COLLECT-CHOICE" "REFUSE")))
         (selected
           (remove-if
            (lambda (form)
              (or (eq (car form) 'define-condition)
                  (and (eq (car form) 'defun) (member (second form) excluded-functions))))
            all-forms))
         (entry (closure-symbol "CLOSURE-DRIVE" :clamsara.protocol-probe))
         (liveness (closure-symbol "PRECISE-LIVENESS" :clamsara.protocol-probe))
         (choice (closure-symbol "COLLECTION-CHOICE" :clamsara.protocol-probe))
         (failure (closure-symbol "REFUSE" :clamsara.protocol-probe))
         (cold-constructors
           (append
            (mapcar (lambda (name) (closure-symbol name :clamsara.protocol-probe))
                    '("MAKE-SPACE" "MAKE-ROOTS" "MAKE-FORWARDING" "MAKE-MARKS" "MAKE-WORK"))
            (list (closure-symbol "MAKE-MODEL" :clamsara.probe.records)
                  (closure-symbol "MAKE-MODEL" :clamsara.probe.words)))))
    (dolist (slice (list (list '(:clamsara-actual-precise-cohort) selected excluded-functions)
                        (list '(:clamsara-runtime-precise-cohort)
                              (remove-if (lambda (form)
                                           (and (eq (car form) 'defun)
                                                (member (second form) cold-constructors))) selected)
                              (append excluded-functions cold-constructors))))
      (destructuring-bind (identity forms excluded) slice
        (let ((result (closure-attempt identity forms (list entry)
                                       (list (list entry (list liveness choice)))
                                       :external-operations (list failure))))
          (setf (getf result :selected-definitions) (length forms)
                (getf result :excluded-functions) excluded)
          (when (eq :closed (getf result :status))
            ;; A close is not a run with matching materialized owner records.
            (setf (getf result :execution) :not-attempted-no-materialized-entry-graph))
          (remf result :unit)
          (closure-print-result "actual precise cohort" result)
          (push result receipts)))))

  (with-open-file (stream (merge-pathnames "receipt.sexp" *closure-artifacts*)
                          :direction :output :if-exists :supersede)
    (let ((*print-readably* t) (*print-pretty* t))
      (write (list :scope :hosted-source-closure-diagnostic
                   :snowgrave-revision
                   (string-trim '(#\Newline #\Return)
                                (uiop:run-program (list "git" "-C" (namestring *closure-snowgrave*)
                                                        "rev-parse" "HEAD") :output :string))
                   :snowgrave-source-status
                   (string-trim '(#\Newline #\Return)
                                (uiop:run-program (list "git" "-C" (namestring *closure-snowgrave*)
                                                        "status" "--porcelain") :output :string))
                   :source-hashes
                   (mapcar (lambda (file)
                             (list :file (enough-namestring file *closure-paper-directory*)
                                   :sha256
                                   (subseq (uiop:run-program (list "sha256sum" (namestring file))
                                                             :output :string) 0 64)))
                           (append implementation-files
                                   (list control-file combination-file driver-file
                                         (merge-pathnames "run.lisp" *closure-probe-directory*)
                                         (merge-pathnames "fresh.lisp" *closure-probe-directory*))))
                   :attempts (nreverse receipts)) :stream stream)
      (terpri stream)))
  (format t "Receipt: ~A~%" (merge-pathnames "receipt.sexp" *closure-artifacts*)))
