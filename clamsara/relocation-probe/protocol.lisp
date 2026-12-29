(defpackage #:clamsara.relocation-probe
  (:use #:cl #:clamsara.protocol-probe)
  (:export
   #:run-tests #:make-plan #:run-relocation #:relocation-plan
   #:plan-space #:plan-model #:plan-roots #:plan-view #:plan-phase
   #:root-provider #:provider-roots #:root-site-bound #:stable-root-sites-p
   #:map-root-sites #:visit-root-site #:object-sites-unique-p
   #:repair-site-identities-p #:repair-site-identity
   #:old-coordinate-view #:view-phase #:view-count #:view-start #:view-object
   #:view-size #:view-live-p #:view-target #:mark-view-index #:assign-view-target
   #:enter-view-phase #:resolve-old-reference
   #:retention-policy #:precise-retention #:all-allocated-retention #:establish-retention
   #:destination-policy #:address-order-placement #:assign-destinations
   #:leftward-transport #:transport-supported-p #:transport-one #:transport-allocations
   #:reference-repairer #:repair-references #:note-destructive-effect
   #:pin-owner #:pinned-starts))
(in-package #:clamsara.relocation-probe)

;;; HOSTED ADDRESS-ORDER RELOCATION REPLAY. These additional semantic seams
;;; are not implementations of Claimore OVC or an overhead/native profile.

(defclass root-provider (component)
  ((roots :initarg :roots :type root-set :reader provider-roots)))
(defclass duplicate-root-provider (root-provider) ())
(defclass unkeyed-root-provider (root-provider) ())
(defgeneric root-site-bound (provider))
(defgeneric stable-root-sites-p (provider)
  (:documentation "Admit bounded stable root keys and canonical repair identities.
Every callback owner must support REPAIR-SITE-IDENTITY for the protected interval;
all aliases of a physical site must agree with the object scanner's identity."))
(defgeneric map-root-sites (provider visitor state))
(defgeneric visit-root-site (visitor owner location site-key state))

;;; Destructive repair needs the SAME physical identity from both traversals.
;;; An owner normalizes a borrowed location into a stable storage identity plus
;;; an integer site key. Distinct owner/views aliasing one physical cell must
;;; return the same pair; identity is not necessarily the calling owner. These
;;; are canonical scalar keys, not retained borrowed location descriptors.
(defgeneric repair-site-identities-p (owner))
(defgeneric repair-site-identity (owner location)
  (:documentation "Normalize a borrowed location to stable storage identity and scalar key.
The storage identity is compared by EQ, the nonnegative integer key by EQL.
Distinct owner/views of one physical site must agree. The result remains valid
through the protected reference-repair interval; no borrowed descriptor escapes."))
(defmethod repair-site-identities-p (owner) (declare (ignore owner)) nil)
(defmethod repair-site-identities-p ((owner root-set)) t)
(defmethod repair-site-identities-p ((owner clamsara.probe.records:record-model)) t)
(defmethod repair-site-identities-p ((owner clamsara.probe.words:word-model)) t)
(defmethod repair-site-identity ((owner root-set) location) (values owner location))
(defmethod repair-site-identity ((owner clamsara.probe.records:record-model) location)
  (values owner location))
(defmethod repair-site-identity ((owner clamsara.probe.words:word-model) location)
  (values owner location))

(defmethod root-site-bound ((provider root-provider))
  (length (root-values (provider-roots provider))))
(defmethod stable-root-sites-p ((provider root-provider)) t)
(defmethod stable-root-sites-p ((provider unkeyed-root-provider)) nil)
(defmethod map-root-sites ((provider root-provider) visitor state)
  (let ((roots (provider-roots provider)))
    (dotimes (index (root-site-bound provider))
      (visit-root-site visitor roots index index state))))
(defmethod map-root-sites :after ((provider duplicate-root-provider) visitor state)
  ;; A second complete traversal reuses the SAME physical-site identities.
  (let ((roots (provider-roots provider)))
    (dotimes (index (root-site-bound provider))
      (visit-root-site visitor roots index index state))))

(defgeneric object-sites-unique-p (model))
;; True promises uniqueness across the complete old-live-object traversal,
;; not disjointness from roots. Root/field aliases use REPAIR-SITE-IDENTITY.
(defmethod object-sites-unique-p ((model object-model)) nil)
(defmethod object-sites-unique-p ((model clamsara.probe.records:record-model)) t)
(defmethod object-sites-unique-p ((model clamsara.probe.words:word-model)) t)

(defclass pin-owner (component)
  ((starts :initarg :starts :initform #() :reader pinned-starts)))
(defgeneric transport-supported-p (transport model))
(defgeneric transport-one (transport model old-object destination state))

(defclass leftward-transport (component) ())
(defmethod transport-supported-p ((transport leftward-transport) model)
  (declare (ignore model)) nil)
(defmethod transport-supported-p ((transport leftward-transport)
                                 (model clamsara.probe.records:record-model)) t)
(defmethod transport-supported-p ((transport leftward-transport)
                                 (model clamsara.probe.words:word-model)) t)
(defmethod transport-one ((transport leftward-transport)
                         (model clamsara.probe.records:record-model)
                         old-object destination state)
  (declare (ignore state))
  ;; Record copying initializes a different record. Retire only its OLD index.
  (let ((new-object (copy-object model old-object destination)))
    (retire-object model old-object)
    new-object))
(defmethod transport-one ((transport leftward-transport)
                         (model clamsara.probe.words:word-model)
                         old-object destination state)
  (declare (ignore state))
  ;; The public copy operation copies low to high: memmove-safe for leftward
  ;; overlap. The arena has no model-owned old-address descriptor to remove.
  ;; Clearing the entire old byte interval here WOULD erase the new object.
  (copy-object model old-object destination))

(defclass destination-policy (component) ())
(defclass address-order-placement (destination-policy) ())
(defclass retention-policy (component) ())
(defclass precise-retention (retention-policy)
  ((work :initarg :work) (head :initform 0) (tail :initform 0)))
(defclass all-allocated-retention (retention-policy) ())
(defclass reference-repairer (component)
  ((root-seen :initarg :root-seen)
   (root-storage-identities :initarg :root-storage-identities)
   (root-site-keys :initarg :root-site-keys)))

(defclass old-coordinate-view (component)
  ((starts :initarg :starts) (objects :initarg :objects)
   (sizes :initarg :sizes) (targets :initarg :targets) (marks :initarg :marks)
   (count :initform 0) (base :initform 0) (limit :initform 0)
   (phase :initform :expired :reader view-phase)))

(defun make-view (capacity)
  (make-instance 'old-coordinate-view
                 :starts (make-array capacity :initial-element nil)
                 :objects (make-array capacity :initial-element nil)
                 :sizes (make-array capacity :initial-element 0)
                 :targets (make-array capacity :initial-element nil)
                 :marks (make-array capacity :element-type 'bit :initial-element 0)))
(defun make-retention (capacity)
  (make-instance 'precise-retention :work (make-array capacity :initial-element nil)))

(defclass relocation-plan (component)
  ((space :initarg :space :type allocated-space :reader plan-space)
   (model :initarg :model :type object-model :reader plan-model)
   (roots :initarg :roots :type root-provider :reader plan-roots)
   (view :initarg :view :type old-coordinate-view :reader plan-view)
   (retention :initarg :retention :type retention-policy :reader plan-retention)
   (placement :initarg :placement :type destination-policy :reader plan-placement)
   (transport :initarg :transport :type leftward-transport :reader plan-transport)
   (repairer :initarg :repairer :type reference-repairer :reader plan-repairer)
   (pins :initarg :pins :type pin-owner :reader plan-pins)
   (phase :initform :idle :reader plan-phase)
   (moved :initform 0 :reader plan-moved)
   (root-writes :initform 0 :reader plan-root-writes)
   (components :initform 0 :reader plan-component-count)))

(defun make-plan (space model roots &key (capacity 32) (root-bound 16)
                                       (retention (make-retention capacity))
                                       (placement (make-instance 'address-order-placement))
                                       (transport (make-instance 'leftward-transport))
                                       (pins (make-instance 'pin-owner)))
  (let ((plan (make-instance 'relocation-plan :space space :model model :roots roots
                             :view (make-view capacity) :retention retention
                             :placement placement :transport transport :pins pins
                             :repairer (make-instance 'reference-repairer
                                                      :root-seen (make-array root-bound
                                                                             :element-type 'bit
                                                                             :initial-element 0)
                                                      :root-storage-identities
                                                      (make-array root-bound :initial-element nil)
                                                      :root-site-keys
                                                      (make-array root-bound :initial-element nil)))))
    (unless (transport-supported-p transport model)
      (error "No bound overlap-safe transport for this model"))
    (setf (slot-value plan 'components) (length (cold-component-graph plan)))
    plan))

(define-condition relocation-refusal (error)
  ((reason :initarg :reason :reader refusal-reason)))
(defun refuse (reason) (error 'relocation-refusal :reason reason))
(defgeneric establish-retention (policy view model roots))
(defgeneric assign-destinations (policy view model space))
(defgeneric repair-references (repairer plan))
(defgeneric transport-allocations (transport plan))
