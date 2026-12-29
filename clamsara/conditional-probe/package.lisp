(defpackage #:clamsara.conditional-probe
  (:use #:cl #:clamsara.protocol-probe)
  (:export #:run-tests #:map-conditional-locations #:map-entry-conditionals
           #:visit-weak-location #:visit-ephemeron-locations #:deactivate-ephemeron
           #:reference-status #:retention-version #:map-retained-objects
           #:visit-retained-object #:seal-reachability-view
           #:open-finalizer-selection #:map-finalizer-registrations
           #:visit-finalizer-registration #:select-finalizer
           #:map-selected-finalizer-locations #:freeze-finalizer-selection
           #:publish-finalizer-batch #:cancel-finalizer-selection
           #:map-registry-roots #:acquire-registry #:release-registry #:registry-held-p
           #:run-finalizer #:observe-run #:conditional-liveness #:conditional-choice
           #:conditional-visitor #:choice-registry #:choice-semantics #:choice-observer
           #:choice-batch #:note-protected-effect #:drain-strong-work #:model-of
           #:retention-visitor-of #:make-conditional-action #:make-conditional-choice))
(in-package #:clamsara.conditional-probe)

;;; Conditional roles from the manuscript. The concrete providers are hosted.
(defgeneric map-conditional-locations (model object visitor state))
(defgeneric map-entry-conditionals (choice stop visitor state))
(defgeneric visit-weak-location (visitor owner identity location cleared-value state))
(defgeneric visit-ephemeron-locations
    (visitor owner identity key-location value-location active-p state))
(defgeneric deactivate-ephemeron (owner identity key-location value-location state))
(defgeneric reference-status (action value view state))
(defgeneric retention-version (action state))
(defgeneric map-retained-objects (action visitor state))
(defgeneric visit-retained-object (visitor object state))
(defgeneric seal-reachability-view (action state))
(defgeneric open-finalizer-selection (registry state))
(defgeneric map-finalizer-registrations (registry visitor state))
(defgeneric visit-finalizer-registration
    (visitor registry token owner referent-location state))
(defgeneric select-finalizer (registry batch token expected-referent state))
(defgeneric map-selected-finalizer-locations (registry batch visitor state))
(defgeneric freeze-finalizer-selection (registry batch state))
(defgeneric publish-finalizer-batch (registry batch state))
(defgeneric cancel-finalizer-selection (registry batch state))

;;; Supporting owner operations missing signatures in the proposal. These are
;;; explicit provider APIs, not coordinator access to private representation.
(defgeneric map-registry-roots (registry visitor state))
(defgeneric acquire-registry (registry owner))
(defgeneric release-registry (registry owner))
(defgeneric registry-held-p (registry))
(defgeneric run-finalizer (callback registry token context))
(defgeneric observe-run (observer event choice))
(defmethod observe-run ((observer null) event choice)
  (declare (ignore event choice)) (values))

(defclass conditional-liveness (precise-liveness) ())
(defclass weak-before-retention (component) ())
(defclass weak-after-retention (component) ())
(defgeneric judgment-view (semantics ordinary-view))
(defmethod judgment-view ((semantics weak-before-retention) ordinary-view) ordinary-view)
(defmethod judgment-view ((semantics weak-after-retention) ordinary-view)
  (declare (ignore ordinary-view)) :survival)

(defclass conditional-choice (collection-choice)
  ((registry :initarg :registry :type component :reader choice-registry)
   (semantics :initarg :semantics :type component :reader choice-semantics)
   (batch :initform nil :accessor choice-batch)
   (ordinary-view :initform nil :accessor ordinary-view)
   (observer :initarg :observer :initform nil :reader choice-observer)
   (conditional-visitor :initarg :conditional-visitor :type component
                        :reader choice-conditional-visitor)))

(defclass conditional-visitor (component)
  ((mode :initform :closure :accessor visitor-mode)
   (view :initform :survival :accessor visitor-view)))

;;; This is an explicit public owner bridge, defined in actions.lisp. It keeps
;;; mutation of the inherited choice's private phase inside its owning package.
(defgeneric note-protected-effect (choice))
(defgeneric drain-strong-work (choice))
(defgeneric model-of (choice))
(defgeneric retention-visitor-of (choice))
(defgeneric make-conditional-action (source destination model))
(defgeneric make-conditional-choice (source model entries action semantics registry observer))
