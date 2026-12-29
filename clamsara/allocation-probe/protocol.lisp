(defpackage #:clamsara.allocation-probe
  (:use #:cl #:clamsara.protocol-probe)
  (:shadow #:reserve-extent #:publish-allocation #:release-allocation
           #:map-allocations #:visit-allocation)
  (:export #:run-tests #:representation-model #:client-backend
           #:make-request #:request-kind #:request-count #:request-payload #:request-roots
           #:allocation-layout #:reserve-extent #:initialize-representation
           #:publish-allocation #:discard-private-representation #:abandon-reservation
           #:copy-layout #:copy-representation #:map-allocations #:visit-allocation
           #:allocated-reference #:release-allocation #:retire-published-representation
           #:allocation-space #:make-allocation-space #:space-backend #:space-model
           #:allocation-count #:reservation-allocator #:make-allocator #:allocator-domain
           #:protection-owner #:make-owner #:acquire-owner #:release-owner #:owner-held-p
           #:allocation-state #:make-state #:state-phase #:state-owner #:state-model
           #:state-allocator #:claim-present-p #:claim-start #:claim-size #:claim-reference
           #:claim-initializing #:claim-initialized #:claim-discarded
           #:allocation-visitor #:publication-policy #:publication-effect
           #:layout-valid-p #:check-claim #:contract-fault #:call-held #:invoke-owned
           #:logical-payload #:copy-expanded-p #:current-reference-fields
           #:canonical-storage-interval
           #:make-record-client #:make-word-client))
(in-package #:clamsara.allocation-probe)

;;; Hosted, exclusive uninterrupted-domain profile. The protection token below
;;; excludes only its explicit domains, not an assumed global mutator stop.
;;; No interruptible/refill path, native layout or allocation-freedom is claimed.

(define-condition allocation-contract-fault (error)
  ((code :initarg :code :reader fault-code)))
(defun contract-fault (code) (error 'allocation-contract-fault :code code))

(defstruct (shape-request (:constructor make-request (kind count payload roots))
                         (:conc-name request-))
  (kind nil :read-only t) (count 0 :read-only t) (payload 0 :read-only t)
  (roots nil :read-only t))

(defclass representation-model (component)
  ((backend :initarg :backend :type object-model :reader client-backend)))
(defclass publication-policy (component) ())
(defgeneric publication-effect (policy space start reference state))
(defmethod publication-effect ((policy publication-policy) space start reference state)
  (declare (ignore space start reference state)) (values))

(defclass allocation-space (component)
  ((backend :initarg :backend :type allocated-space :reader space-backend)
   (model :initarg :model :type representation-model :reader space-model)
   (publication :initarg :publication :type publication-policy :reader space-publication)
   (storage-identity :initarg :storage-identity)
   (physical-base :initarg :physical-base) (physical-limit :initarg :physical-limit)
   (holder :initform nil) (allocator :initform nil)
   (enumerator :initform nil) (enumeration-start :initform nil)))
(defgeneric canonical-storage-interval (model base limit))
;; Cold profile admission data: one identity entry per physical backing store,
;; one list link per domain. Aliased client views must normalize identically.
;; Domain lifetimes cover the backing store; there is no hot unregister path.
(defvar *storage-domains* (make-hash-table :test 'eq))
(defun make-allocation-space (model base limit capacity &optional (publication (make-instance 'publication-policy)))
  (multiple-value-bind (identity physical-base physical-limit) (canonical-storage-interval model base limit)
    (unless (and identity (integerp physical-base) (integerp physical-limit)
                 (<= 0 physical-base) (< physical-base physical-limit)
                 (= (- physical-limit physical-base) (- limit base)))
      (contract-fault :invalid-storage-interval))
    (dolist (old (gethash identity *storage-domains*))
      (when (and (< physical-base (slot-value old 'physical-limit))
                 (< (slot-value old 'physical-base) physical-limit))
        (contract-fault :overlapping-domains)))
    (let ((space (make-instance 'allocation-space :backend (make-space base limit capacity)
                                :model model :publication publication :storage-identity identity
                                :physical-base physical-base :physical-limit physical-limit)))
      (push space (gethash identity *storage-domains*))
      space)))
(defun allocation-count (space) (space-count (space-backend space)))

(defclass reservation-allocator (component)
  ((space :initarg :space :type allocation-space :reader allocator-domain)
   (claims :initarg :claims)))
(defun make-allocator (space &optional (claim-capacity 8))
  (when (slot-value space 'allocator) (contract-fault :duplicate-allocator))
  (unless (typep claim-capacity '(integer 1 256)) (contract-fault :claim-capacity))
  (let ((allocator (make-instance 'reservation-allocator :space space
                                  :claims (make-array claim-capacity :initial-element nil))))
    (setf (slot-value space 'allocator) allocator)
    allocator))

(defclass protection-owner (component)
  ((spaces :initarg :spaces) (active :initform nil) (claims :initform 0)
   (states :initform nil)
   (held :initform nil :reader owner-held-p)))
(defun make-owner (&rest spaces)
  (unless (= (length spaces) (length (remove-duplicates spaces :test #'eq)))
    (contract-fault :duplicate-domain))
  (make-instance 'protection-owner :spaces (coerce spaces 'vector)))
(defun acquire-owner (owner)
  (when (or (slot-value owner 'active) (owner-held-p owner)) (contract-fault :owner-active))
  (loop for space across (slot-value owner 'spaces)
        do (when (slot-value space 'holder) (contract-fault :domain-already-owned))
           ;; A displaced view may have changed between protected intervals.
           ;; Revalidate the cold canonical mapping before any lease effects.
           (multiple-value-bind (identity base limit)
               (canonical-storage-interval (space-model space) (space-base (space-backend space))
                                           (space-limit (space-backend space)))
             (unless (and (eq identity (slot-value space 'storage-identity))
                          (= base (slot-value space 'physical-base)) (= limit (slot-value space 'physical-limit)))
               (contract-fault :storage-view-changed))))
  (let ((completed nil))
    (unwind-protect
         (progn
           (loop for space across (slot-value owner 'spaces)
                 do (acquire-space (space-backend space) owner)
                    (setf (slot-value space 'holder) owner))
           (setf (slot-value owner 'active) t completed t))
      (unless completed (setf (slot-value owner 'held) :acquisition))))
  (values))
(defun release-owner (owner)
  (when (owner-held-p owner) (contract-fault :held-owner))
  (when (find-if (lambda (state) (slot-value state 'invocation-active))
                 (slot-value owner 'states))
    (contract-fault :active-owner-invocation))
  (unless (and (slot-value owner 'active) (zerop (slot-value owner 'claims)))
    (contract-fault :outstanding-claims))
  (loop for space across (slot-value owner 'spaces)
        do (unless (eq (slot-value space 'holder) owner) (contract-fault :wrong-owner)))
  (let ((completed nil))
    (unwind-protect
         (progn
           (loop for space across (slot-value owner 'spaces)
                 do (release-space (space-backend space) owner))
           ;; The wrapper-domain authority remains excluded until the whole
           ;; release loop completes, even if earlier backing leases released.
           (loop for space across (slot-value owner 'spaces)
                 do (setf (slot-value space 'holder) nil))
           (setf (slot-value owner 'active) nil completed t))
      (unless completed (setf (slot-value owner 'held) :owner-release))))
  (values))

(defclass allocation-visitor (component) ())
(defclass allocation-relay (component)
  ((visitor) (space) (state)))
(defclass allocation-state (component)
  ((owner :initarg :owner :type protection-owner :reader state-owner)
   (allocator :initarg :allocator :type reservation-allocator :reader state-allocator)
   (model :initarg :model :type representation-model :reader state-model)
   (relay :initform (make-instance 'allocation-relay) :type allocation-relay :reader state-relay)
   (phase :initform :idle :accessor state-phase)
   (present :initform nil :accessor claim-present-p)
   (start :initform nil :accessor claim-start)
   (size :initform 0 :accessor claim-size)
   (alignment :initform 0) (offset :initform 0) (inventory :initform nil)
   (reference :initform nil :accessor claim-reference)
   (clean :initform t) (enumerating :initform nil)
   (invocation-active :initform nil) (held :initform nil)
   (release-proof :initarg :release-proof :initform nil)))
(defun make-state (owner allocator model &key release-proof)
  (unless (eq model (space-model (allocator-domain allocator))) (contract-fault :wrong-model))
  (let ((state (make-instance 'allocation-state :owner owner :allocator allocator :model model :release-proof release-proof)))
    (push state (slot-value owner 'states))
    state))

(defun require-protection (space state &optional recovery)
  (let ((owner (state-owner state)))
    (unless (and (slot-value owner 'active) (eq (slot-value space 'holder) owner))
      (contract-fault :unprotected-domain))
    (when (and (owner-held-p owner)
               (not (and recovery (typep (owner-held-p owner) 'allocation-state)
                         (slot-value state 'held))))
      (contract-fault :held-owner))))
(defun hold-state (state phase)
  ;; Nested invocations may fail in different states. Keep every obligation;
  ;; a later failure cannot overwrite an earlier state's custody.
  (unless (and (slot-value state 'held)
               (member (state-phase state) '(:held-publication :held-release
                                             :held-abandon :held-enumeration)))
    (setf (state-phase state) phase))
  (setf (slot-value state 'held) t)
  (unless (owner-held-p (state-owner state))
    (setf (slot-value (state-owner state) 'held) state)))
(defun settle-state-hold (state)
  (setf (slot-value state 'held) nil)
  (when (typep (owner-held-p (state-owner state)) 'allocation-state)
    (setf (slot-value (state-owner state) 'held)
          (find-if (lambda (candidate) (slot-value candidate 'held))
                   (slot-value (state-owner state) 'states)))))
(defmacro call-held ((state phase) &body body)
  (let ((completed (gensym "COMPLETED")) (context (gensym "STATE")))
    `(let ((,context ,state) (,completed nil))
       (unwind-protect
            (multiple-value-prog1 (progn ,@body) (setf ,completed t))
         (unless ,completed
           (hold-state ,context ,phase))))))

;;; A replay/host invocation helper, not another framework peer operation.
;;; A provider :AROUND is not globally outermost in an extensible generic.
;;; This caller-owned guard surrounds every selected method combination.
(defvar *invocation-state* nil)
(defvar *invocation-operation* nil)
(defun require-invocation (state operation)
  (unless (and (eq state *invocation-state*) (eq operation *invocation-operation*))
    (contract-fault :missing-invocation-custody)))
(defmacro invoke-owned (operation &rest arguments)
  (let* ((entry (assoc operation
                       '((reserve-extent 5 :held-private t)
                         (initialize-representation 4 :held-private t)
                         (copy-representation 4 :held-private t)
                         (discard-private-representation 3 :held-private t)
                         (publish-allocation 5 :held-publication nil)
                         (abandon-reservation 2 :held-abandon nil)
                         (release-allocation 4 :held-release nil)
                         (map-allocations 3 :held-enumeration nil))))
         (temporaries (loop repeat (length arguments) collect (gensym "ARG")))
         (completed (gensym "COMPLETED")) (previous (gensym "PREVIOUS")))
    (unless (and entry (= (length arguments) (second entry)))
      (error "Not an allocation replay effect invocation: ~S" operation))
    `(let* (,@(mapcar #'list temporaries arguments)
             (*invocation-state* ,(car (last temporaries)))
             (*invocation-operation* ',operation)
             (,previous (slot-value *invocation-state* 'invocation-active))
             (,completed nil))
       ;; The only same-state borrow nesting in this profile is a mapper's
       ;; current-entry release. Release checks the current site before effects.
       (unless (or (null ,previous)
                   (and (eq ,previous 'map-allocations) (eq ',operation 'release-allocation)))
         (contract-fault :state-active-invocation))
       (setf (slot-value *invocation-state* 'invocation-active) ',operation)
       (unwind-protect
            (multiple-value-prog1 (,operation ,@temporaries) (setf ,completed t))
         (setf (slot-value *invocation-state* 'invocation-active) ,previous)
         (unless ,completed
           ,@(when (fourth entry)
               '((setf (slot-value *invocation-state* 'clean) nil)))
           ;; Claim consumption may already have happened. Do not resurrect
           ;; it; retain the original scalar facts and exclude the owner.
           (hold-state *invocation-state* ,(third entry)))))))
(defun check-claim (model start state &optional recovery)
  (require-protection (allocator-domain (state-allocator state)) state recovery)
  (unless (and (eq model (state-model state)) (claim-present-p state)
               (eql start (claim-start state)))
    (contract-fault :wrong-private-claim)))
(defun claim-initializing (state)
  (setf (state-phase state) :initializing (slot-value state 'clean) nil))
(defun claim-initialized (state reference)
  (setf (state-phase state) :private (claim-reference state) reference))
(defun claim-discarded (state)
  (setf (state-phase state) :discarded (slot-value state 'clean) t))

(defgeneric allocation-layout (model request))
(defgeneric reserve-extent (allocator size alignment offset state))
(defgeneric initialize-representation (model request start state))
(defgeneric publish-allocation (space start extent reference state))
(defgeneric discard-private-representation (model start state))
(defgeneric abandon-reservation (allocator state))
(defgeneric copy-layout (model source))
(defgeneric copy-representation (model source destination state))
(defgeneric map-allocations (space visitor state))
(defgeneric visit-allocation (visitor space start extent state))
(defgeneric allocated-reference (model space start state))
(defgeneric release-allocation (space start reference state))
(defgeneric retire-published-representation (model reference state))
(defgeneric logical-payload (model reference))
(defgeneric copy-expanded-p (model reference))
(defgeneric current-reference-fields (model reference))

(defun layout-valid-p (size alignment offset)
  (and (typep size '(integer 1 65535)) (typep alignment '(integer 1 64))
       (zerop (logand alignment (1- alignment)))
       (typep offset '(integer 0 63)) (< offset alignment)
       (zerop (mod size 8)) (zerop (mod offset 8)) (<= 8 alignment)))
