(in-package #:clamsara.conditional-probe)

(defmethod map-entry-conditionals ((choice conditional-choice) stop visitor state)
  ;; This complete-heap fixture admits no outside conditional source. Partial
  ;; incoming conditional enumeration remains an explicit untested obligation.
  (declare (ignore visitor state))
  (unless (eq stop choice) (error "Foreign conditional entry protection"))
  (values))

(defmethod visit-retained-object ((visitor conditional-visitor) object state)
  (map-conditional-locations (model-of state) object visitor state)
  (values))

(defun live-key-p (choice value view)
  (multiple-value-bind (status current write-p)
      (reference-status (choice-action choice) value view choice)
    (declare (ignore current write-p))
    (member status '(:immediate :outside :retained))))

(defun correct-location (choice owner location view &optional (cleared nil clear-dead-p))
  (let ((original (read-reference owner location)))
    (multiple-value-bind (status current write-p)
        (reference-status (choice-action choice) original view choice)
      (case status
        (:unretained
         (unless clear-dead-p (error "Required support was not retained"))
         (unless (eql original cleared)
           (note-protected-effect choice)
           (write-reference owner location cleared)))
        (:retained
         (when write-p
           (note-protected-effect choice)
           (write-reference owner location current)))
        ((:immediate :outside))
        (otherwise (error "Invalid observation result")))))
  (values))

(defmethod visit-weak-location
    ((visitor conditional-visitor) owner identity location cleared state)
  (declare (ignore identity))
  (when (eq (visitor-mode visitor) :repair)
    (correct-location state owner location (visitor-view visitor) cleared))
  (values))

(defmethod visit-ephemeron-locations
    ((visitor conditional-visitor) owner identity key-location value-location active-p state)
  (when active-p
    (let ((enabled (live-key-p state (read-reference owner key-location)
                              (visitor-view visitor))))
      (ecase (visitor-mode visitor)
        (:closure
         (when enabled
           (trace-reference (choice-action state) (read-reference owner value-location) state)))
        (:repair
         (if enabled
             (progn
               (correct-location state owner key-location :survival)
               (correct-location state owner value-location :survival))
             (progn
               (note-protected-effect state)
               (deactivate-ephemeron owner identity key-location value-location state)))))))
  (values))

(defun enumerate-conditionals (choice visitor)
  (map-entry-conditionals choice choice visitor choice)
  (map-retained-objects (choice-action choice) visitor choice)
  (values))

(defun close-ephemerons (choice view)
  (let ((visitor (choice-conditional-visitor choice)) (action (choice-action choice)))
    (setf (visitor-mode visitor) :closure (visitor-view visitor) view)
    (loop for before = (retention-version action choice) do
      (enumerate-conditionals choice visitor)
      (drain-strong-work choice)
      (when (= before (retention-version action choice)) (return))))
  (values))

(defmethod visit-finalizer-registration
    ((visitor conditional-visitor) registry token owner location state)
  (let ((referent (read-reference owner location)))
    (multiple-value-bind (status current write-p)
        (reference-status (choice-action state) referent :survival state)
      (ecase status
        (:unretained (select-finalizer registry (choice-batch state) token referent state))
        (:retained
         (when write-p
           (note-protected-effect state)
           (write-reference owner location current)))
        (:outside)))
    (values)))

(defmethod drive-precise :after ((liveness conditional-liveness) (choice conditional-choice))
  (close-ephemerons choice :survival)
  (setf (ordinary-view choice)
        (if (typep (choice-semantics choice) 'weak-before-retention)
            (seal-reachability-view (choice-action choice) choice) :survival))
  (map-finalizer-registrations (choice-registry choice)
                               (choice-conditional-visitor choice) choice)
  (observe-run (choice-observer choice) :selected choice)
  (map-selected-finalizer-locations (choice-registry choice) (choice-batch choice)
                                    (retention-visitor-of choice) choice)
  (drain-strong-work choice)
  (close-ephemerons choice (judgment-view (choice-semantics choice) (ordinary-view choice)))
  (observe-run (choice-observer choice) :retained choice)
  (note-protected-effect choice)
  (freeze-finalizer-selection (choice-registry choice) (choice-batch choice) choice)
  (let ((visitor (choice-conditional-visitor choice)))
    (setf (visitor-mode visitor) :repair
          (visitor-view visitor) (judgment-view (choice-semantics choice) (ordinary-view choice)))
    (enumerate-conditionals choice visitor))
  (observe-run (choice-observer choice) :repaired choice)
  (values))
