;;;; Report the next admission gate for unchanged collector source.
;;;; Refusal is an observation, never a permanent expected outcome.
(require :asdf)
(load (merge-pathnames "run.lisp" (uiop:pathname-directory-pathname *load-truename*)))
(in-package #:clamsara.entry-graph-probe)
(load (merge-pathnames "records.lisp" *providers*))
(load (merge-pathnames "../closure-probe/driver-entry.lisp" *directory*))

(defun driver-source-forms ()
  (provider-forms
   (append (mapcar (lambda (file) (merge-pathnames file *providers*))
                   '("storage.lisp" "tracing.lisp" "records.lisp" "words.lisp"))
           (list (merge-pathnames "../closure-probe/driver-entry.lisp" *directory*)))
   (constantly t)))

(defun source-generics (forms)
  (let ((names
          (remove-duplicates
           (append
            (loop for form in forms when (member (car form) '(defgeneric defmethod)) collect (second form))
            (loop for form in forms when (eq (car form) 'defclass) append
              (loop for slot in (fourth form) when (consp slot) append
                (loop for (key name) on (cdr slot) by #'cddr
                      when (member key '(:reader :writer :accessor)) collect name
                      when (eq key :accessor) collect (list 'setf name))))) :test #'equal)))
    ;; Initialization is one existing paired protocol, not an extra exception.
    (when (intersection names '(initialize-instance shared-initialize))
      (dolist (name '(initialize-instance shared-initialize)) (pushnew name names)))
    names))

(defvar *driver-outcomes* nil)
(in-package #:clamsara.protocol-probe)
(defun report-next-driver (tag forms)
  (let* ((model (clamsara.probe.words:make-model)) (source (make-space 0 1024 8))
         (source-allocator (make-instance 'first-fit-allocator :space source))
         (object (allocate-in-space source-allocator model :pair '(nil nil)))
         (roots (make-roots (list object object))) (destination (make-space 4096 12288 8))
         (allocator (make-instance 'monotonic-allocator :space destination)) (fact (make-forwarding 8))
         (action (make-instance 'copying-action :source source :model model :allocator allocator :forwarding fact))
         (liveness (make-instance 'precise-liveness))
         (choice (make-choice :source source :model model :entries roots :liveness liveness :action action))
         (installed-p nil))
    (acquire-domain action choice) (prepare-action action choice)
    (unwind-protect
         (handler-case
             (let* ((classes (loop for form in forms when (eq (car form) 'defclass) collect (second form)))
                    (imports
                      (append (list (list :keys (slot-value fact 'keys)) (list :values (slot-value fact 'values))
                                    (list :root-values (root-values roots))
                                    (list :words (slot-value model 'clamsara.probe.words::words)))
                              (loop for space in (list source destination) for prefix in '(:source :destination) append
                                (loop for slot in '(starts extents objects)
                                      collect (list (list prefix (symbol-name slot)) (slot-value space slot))))))
                    (unit (snowgrave:close-source-unit
                           (list :forms forms) :unit-name (list :clamsara-entry-graph-next-driver tag)
                           :closed-classes classes
                           :closed-generics (clamsara.entry-graph-probe::source-generics forms)
                           :universe (append classes '(number symbol vector cons function t))
                           :entries '(closure-drive)
                           :external-domains (list (list 'closure-drive (list (list 'eql liveness) (list 'eql choice))))
                           :native-bindings imports :external-operations '(refuse))))
               (setf installed-p t)
               (push (list unit imports) clamsara.entry-graph-probe::*installations*)
               (funcall (clamsara.entry-graph-probe::fixed-function unit 'closure-drive))
               (assert (= (aref (root-values roots) 0) 4096))
               (assert (= (aref (root-values roots) 0) (aref (root-values roots) 1)))
               (push (list tag :definitions (length forms) :outcome :executed)
                     clamsara.entry-graph-probe::*driver-outcomes*)
               (format t "~S executed unchanged driver; imported roots repaired and installation retained.~%" tag))
           (snowgrave:snowgrave-error (condition)
             ;; Only an admission failure is a reported next gate. An error
             ;; after successful installation is a failing execution replay.
             (when installed-p (error condition))
             (let* ((key (snowgrave:error-source-key condition))
                    (position (and (listp key) (second key)))
                    (definition (when (and (integerp position) (<= 1 position (length forms)))
                                  (subseq (nth (1- position) forms) 0 2)))
                    (result (list tag :definitions (length forms) :outcome :refused
                                  :feature (snowgrave:error-feature condition) :source key :definition definition)))
               (push result clamsara.entry-graph-probe::*driver-outcomes*)
               (format t "~&~S~%  ~A~%" result condition))))
      ;; Failure retains original authority; success retains installed authority.
      (unless installed-p
        (assert (and (eq choice (slot-value source 'held)) (eq choice (slot-value destination 'held))))
        (release-domain action choice)))))

(let* ((all (clamsara.entry-graph-probe::driver-source-forms))
       ;; Exact selection used by closure-probe/run.lisp, without rewriting bodies.
       (excluded '(cold-component-graph make-choice allocate-in-space collect-choice refuse))
       (selected (remove-if (lambda (form)
                              (or (eq (car form) 'define-condition)
                                  (and (eq (car form) 'defun) (member (second form) excluded)))) all))
       (cold '(make-space make-roots make-forwarding make-marks make-work
               clamsara.probe.records:make-model clamsara.probe.words:make-model))
       (runtime (remove-if (lambda (form) (and (eq (car form) 'defun) (member (second form) cold))) selected)))
  (assert (= 170 (length runtime))) (assert (= 177 (length selected)))
  (report-next-driver :runtime-170 runtime)
  (report-next-driver :full-177 selected)
  (clamsara.entry-graph-probe::write-receipt
   "next-driver-receipt.sexp" (reverse clamsara.entry-graph-probe::*driver-outcomes*)))
