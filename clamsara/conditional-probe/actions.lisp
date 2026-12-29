;;; Existing action/choice implementation details are confined to their owner.
(in-package #:clamsara.protocol-probe)

(defclass conditional-copying-action (copying-action)
  ((version :initform 0 :accessor conditional-version)
   (used-p :initform nil :accessor conditional-used-p)
   (view :initform (cons nil nil) :reader conditional-view)
   (view-limit :initform nil :accessor conditional-view-limit)))

(defclass retained-mapper (component)
  ((downstream :initarg :downstream :reader mapper-downstream)))
(defclass frontier-measurer (component)
  ((limit :initform 0 :accessor measured-limit)))

(defmethod visit-allocation ((visitor retained-mapper) space start extent object state)
  (declare (ignore space start extent))
  (clamsara.conditional-probe:visit-retained-object (mapper-downstream visitor) object state))
(defmethod visit-allocation ((visitor frontier-measurer) space start extent object state)
  (declare (ignore space object state))
  (setf (measured-limit visitor) (max (measured-limit visitor) (+ start extent))))

;;; Mapper records are constructed with the action, not per ephemeron pass.
(defclass conditional-action (conditional-copying-action)
  ((retained-mapper :initform (make-instance 'retained-mapper :downstream nil)
                    :type retained-mapper :reader action-retained-mapper)
   (frontier-measurer :initform (make-instance 'frontier-measurer)
                      :type frontier-measurer :reader action-frontier-measurer)
   (mapping-p :initform nil :accessor conditional-mapping-p)))

(defun require-conditional-owner (action choice)
  (unless (eq action (choice-action choice)) (error "Foreign conditional action"))
  (require-space-owner (action-source action) choice)
  (require-space-owner (action-destination action) choice))

(defmethod clamsara.conditional-probe:make-conditional-action (source destination model)
  (make-instance 'conditional-action :source source :model model
                 :allocator (make-instance 'monotonic-allocator :space destination)
                 :forwarding (make-forwarding (space-capacity source))))

(defmethod clamsara.conditional-probe:make-conditional-choice
    (source model entries action semantics registry observer)
  (let ((choice (make-instance 'clamsara.conditional-probe:conditional-choice
                               :source source :model model :entries entries :action action
                               :liveness (make-instance 'clamsara.conditional-probe:conditional-liveness)
                               :registry registry :semantics semantics :observer observer
                               :conditional-visitor
                               (make-instance 'clamsara.conditional-probe:conditional-visitor))))
    (setf (clamsara.conditional-probe:choice-batch choice)
          (clamsara.conditional-probe.registry:provision-batch registry choice))
    (validate-action-binding action choice)
    (setf (slot-value choice 'component-count) (length (cold-component-graph choice)))
    choice))

(defmethod clamsara.conditional-probe:note-protected-effect ((choice collection-choice))
  (setf (slot-value choice 'phase) :destructive) (values))
(defmethod clamsara.conditional-probe:model-of ((choice collection-choice))
  (choice-model choice))
(defmethod clamsara.conditional-probe:retention-visitor-of ((choice collection-choice))
  (choice-visitor choice))
(defmethod clamsara.conditional-probe:drain-strong-work ((choice collection-choice))
  ;; Reuse the existing retention visitor and scan machinery, without rewalking roots.
  (loop
    (multiple-value-bind (object present) (next-scan-object (choice-action choice) choice)
      (unless present (return))
      (map-object-locations (choice-model choice) object (choice-visitor choice) choice)))
  (values))

(defmethod acquire-domain :around ((action conditional-action) choice)
  ;; The registry invocation protects callback roots before the first domain
  ;; acquisition can effect a hold and then exit without its terminal receipt.
  (when (conditional-used-p action) (error "Conditional probe action is one-shot"))
  (setf (conditional-used-p action) t)
  (clamsara.conditional-probe:acquire-registry
   (clamsara.conditional-probe:choice-registry choice) choice)
  (call-next-method))
(defmethod release-domain :around ((action conditional-action) choice)
  ;; Invocation custody ends last; a failed source/destination release cannot
  ;; make an enclosing callback think its roots are ordinary mutable state.
  (let ((completed nil))
    (unwind-protect
         (multiple-value-prog1 (call-next-method)
           (clamsara.conditional-probe:release-registry
            (clamsara.conditional-probe:choice-registry choice) choice)
           (setf completed t))
      (unless completed (setf (slot-value choice 'phase) :held)))))
(defmethod prepare-action :after ((action conditional-action) choice)
  (setf (conditional-version action) 0 (conditional-view-limit action) nil
        (car (conditional-view action)) choice)
  (multiple-value-bind (batch status reason)
      (clamsara.conditional-probe:open-finalizer-selection
       (clamsara.conditional-probe:choice-registry choice) choice)
    (unless (eq status :ready) (refuse reason))
    (setf (clamsara.conditional-probe:choice-batch choice) batch)))

(defmethod map-entry-locations :after
    ((choice clamsara.conditional-probe:conditional-choice) stop visitor state)
  (unless (eq stop choice) (error "Foreign conditional root protection"))
  (clamsara.conditional-probe:map-registry-roots
   (clamsara.conditional-probe:choice-registry choice) visitor state))

(defmethod trace-reference :around ((action conditional-action) value state)
  (multiple-value-bind (status ignored changed)
      (clamsara.conditional-probe:reference-status action value :survival state)
    (declare (ignore ignored changed))
    (multiple-value-prog1 (call-next-method)
      (when (eq status :unretained) (incf (conditional-version action))))))

(defmethod clamsara.conditional-probe:reference-status
    ((action conditional-action) value view choice)
  (require-conditional-owner action choice)
  (unless (or (eq view :survival)
              (and (eq view (conditional-view action))
                   (eq (car view) choice) (conditional-view-limit action)))
    (error "Foreign or expired reachability view"))
  (multiple-value-bind (start reference-p) (reference-start (action-model action) value)
    (unless reference-p
      (return-from clamsara.conditional-probe:reference-status
        (values :immediate value nil)))
    (let ((destination (action-destination action)) (current nil))
      (cond ((space-allocated-p (action-source action) start)
             (multiple-value-bind (forwarded present)
                 (forwarding-ref (copy-forwarding action) start)
               (unless present
                 (return-from clamsara.conditional-probe:reference-status
                   (values :unretained nil nil)))
               (setf current forwarded)))
            ((space-allocated-p destination start) (setf current start))
            (t (error "Foreign or stale reference in full-domain conditional probe")))
      (if (and (not (eq view :survival)) (>= current (conditional-view-limit action)))
          (values :unretained nil nil)
          (let ((corrected (rebuild-reference (action-model action) value current)))
            (values :retained corrected (not (eql value corrected))))))))

(defmethod clamsara.conditional-probe:retention-version ((action conditional-action) state)
  (require-conditional-owner action state)
  (conditional-version action))
(defmethod clamsara.conditional-probe:map-retained-objects
    ((action conditional-action) visitor state)
  (require-conditional-owner action state)
  (when (conditional-mapping-p action) (error "Nested retained enumeration is unsupported"))
  (let ((mapper (action-retained-mapper action)))
    (setf (conditional-mapping-p action) t (slot-value mapper 'downstream) visitor)
    (unwind-protect (map-allocations (action-destination action) mapper state)
      (setf (conditional-mapping-p action) nil (slot-value mapper 'downstream) nil)))
  (values))
(defmethod clamsara.conditional-probe:seal-reachability-view ((action conditional-action) state)
  (require-conditional-owner action state)
  ;; This owner provisions one frozen view. Repeating the seal must not enlarge
  ;; an existing L snapshot when later finalizer retention has grown S.
  (when (conditional-view-limit action)
    (return-from clamsara.conditional-probe:seal-reachability-view (conditional-view action)))
  (let ((visitor (action-frontier-measurer action)))
    (setf (measured-limit visitor) (space-base (action-destination action)))
    (map-allocations (action-destination action) visitor state)
    (setf (conditional-view-limit action) (measured-limit visitor)))
  (conditional-view action))

(defmethod finish-action :after ((action conditional-action) choice)
  (clamsara.conditional-probe:publish-finalizer-batch
   (clamsara.conditional-probe:choice-registry choice)
   (clamsara.conditional-probe:choice-batch choice) choice)
  (clamsara.conditional-probe:observe-run
   (clamsara.conditional-probe:choice-observer choice) :published choice))

;;; Supporting public owner operation for callback-triggered subsequent runs.
(defun make-successor-choice (choice entries observer)
  (let* ((old (choice-action choice)) (source (action-destination old))
         (destination (action-source old)) (model (action-model old)))
    (clamsara.conditional-probe:make-conditional-choice
     source model entries
     (clamsara.conditional-probe:make-conditional-action source destination model)
     (clamsara.conditional-probe:choice-semantics choice)
     (clamsara.conditional-probe:choice-registry choice) observer)))
(export 'make-successor-choice)
