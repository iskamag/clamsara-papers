(defpackage #:clamsara.conditional-probe.registry
  (:use #:cl #:clamsara.protocol-probe)
  (:export #:registry #:make-registry #:register-finalizer #:drain-finalizers
           #:cancel-finalizer
           #:registry-status #:registration-count #:running-referent
           #:registration-referent #:callback-root #:support-root
           #:terminal-count #:callback-error-count #:pending-count
           #:selected-count #:inject-freeze-fault #:token-sequence #:provision-batch))
(in-package #:clamsara.conditional-probe.registry)

(defstruct (registration-token (:constructor make-registration-token (owner index)))
  (owner nil :read-only t) (index 0 :read-only t))
(defstruct (batch-token (:constructor make-batch-token (registry run)))
  (registry nil :read-only t) (run nil :read-only t) (used-p nil))
(defun provision-batch (registry run)
  "Cold provisioning: an immutable run identity, never reissued to another run."
  (make-batch-token registry run))

;;; The registry is a fixed owner. Its reference planes make logical rooting
;;; explicit; code entries are hosted callbacks, not managed callable objects.
(defclass registry (component)
  ((capacity :initarg :capacity :reader capacity)
   (states :initarg :states :reader states)
   (referents :initarg :referents :reader referents)
   (callbacks :initarg :callbacks :reader callbacks)
   (supports :initarg :supports :reader supports)
   (entries :initarg :entries :reader entries)
   (expected :initarg :expected :reader expected)
   (selected :initarg :selected :reader selected)
   (candidates :initarg :candidates :reader candidates)
   (tokens :initarg :tokens :reader tokens)
   (count :initform 0 :reader registration-count)
   (held :initform nil :accessor held)
   ;; Invocation custody precedes callbacks/space acquisition, and survives
   ;; unknown exits even when the physical hold has not yet/has already changed.
   (invocation :initform nil :accessor invocation)
   (batch-state :initform :idle :accessor batch-state)
   (batch :initform nil :accessor batch)
   (errors :initform 0 :reader callback-error-count)
   (freeze-fault :initform nil :accessor freeze-fault)
   (borrow-epoch :initform 0 :accessor borrow-epoch)
   (borrow-plane :initform nil :accessor borrow-plane)
   (borrow-index :initform nil :accessor borrow-index)))

(defun make-registry (&optional (capacity 12))
  ;; Borrow encodings reserve eight bits for a slot ordinal.
  (unless (typep capacity '(integer 1 256)) (error "Unsupported registry index bound"))
  (flet ((plane (value) (make-array capacity :initial-element value)))
    (let ((registry (make-instance 'registry :capacity capacity :states (plane :free)
                                   :referents (plane nil) :callbacks (plane nil) :supports (plane nil)
                                   :entries (plane nil) :expected (plane nil) :selected (plane nil)
                                   :candidates (plane nil) :tokens (plane nil))))
      (dotimes (index capacity)
        (setf (aref (tokens registry) index) (make-registration-token registry index)))
      registry)))

(defun registration-index (registry token)
  (unless (and (registration-token-p token) (eq (registration-token-owner token) registry)
               (< (registration-token-index token) (registration-count registry)))
    (error "Foreign finalizer token"))
  (registration-token-index token))
(defun token-sequence (registry token) (1+ (registration-index registry token)))
(defun registry-status (registry token)
  (aref (states registry) (registration-index registry token)))
(defun registration-referent (registry token)
  (aref (referents registry) (registration-index registry token)))
(defun callback-root (registry token)
  (aref (callbacks registry) (registration-index registry token)))
(defun support-root (registry token)
  (aref (supports registry) (registration-index registry token)))
(defun terminal-count (registry)
  (+ (count :done (states registry)) (count :cancelled (states registry))))
(defun pending-count (registry) (count :pending (states registry)))
(defun selected-count (registry) (count t (selected registry)))
(defun inject-freeze-fault (registry) (setf (freeze-fault registry) t))

(defun register-finalizer (registry model space referent entry callback support)
  "Hosted public registration; CURRENT ALLOCATED referent admission is explicit.
Token identities are never reused in this bounded fixture. Callback/support are
modeled managed roots; ENTRY is hosted code whose own native ABI is unproved."
  (when (clamsara.conditional-probe:registry-held-p registry) (error "Registry writers are frozen"))
  (multiple-value-bind (start reference-p) (reference-start model referent)
    (unless (and reference-p (space-allocated-p space start))
      (return-from register-finalizer (values nil :refused :invalid-referent))))
  (dolist (value (list callback support))
    (multiple-value-bind (start reference-p) (reference-start model value)
      (when (and reference-p (not (space-allocated-p space start)))
        (return-from register-finalizer (values nil :refused :invalid-support)))))
  (when (= (registration-count registry) (capacity registry))
    (return-from register-finalizer (values nil :refused :registry-capacity)))
  (let ((index (registration-count registry)))
    (setf (aref (referents registry) index) referent
          (aref (callbacks registry) index) callback
          (aref (supports registry) index) support
          (aref (entries registry) index) entry
          (aref (states registry) index) :active)
    (incf (slot-value registry 'count))
    (values (aref (tokens registry) index) :registered nil)))

(defun cancel-finalizer (registry token)
  "Ordinary owner operation; selected or claimed custody cannot be revoked."
  (when (clamsara.conditional-probe:registry-held-p registry) (error "Registry writers are frozen"))
  (let ((index (registration-index registry token)))
    (case (aref (states registry) index)
      (:active
       (setf (aref (states registry) index) :cancelled
             (aref (referents registry) index) nil
             (aref (callbacks registry) index) nil
             (aref (supports registry) index) nil
             (aref (entries registry) index) nil)
       :cancelled)
      ((:frozen :pending :running) :too-late)
      (otherwise :inactive))))

(defmethod clamsara.conditional-probe:acquire-registry :around ((registry registry) owner)
  (when (invocation registry) (error "Registry invocation already owned"))
  (setf (invocation registry) owner)
  ;; No guessed cleanup: any qualifier/primary exit keeps this invocation.
  (call-next-method))
(defmethod clamsara.conditional-probe:acquire-registry ((registry registry) owner)
  (when (held registry) (error "Registry already owned"))
  (setf (held registry) owner))
(defmethod clamsara.conditional-probe:release-registry ((registry registry) owner)
  (unless (eq owner (held registry)) (error "Wrong registry owner"))
  (setf (held registry) nil))
(defmethod clamsara.conditional-probe:release-registry :around ((registry registry) owner)
  (unless (eq owner (invocation registry)) (error "Wrong registry invocation owner"))
  (multiple-value-prog1 (call-next-method)
    ;; Includes the whole primary and every qualifier's terminal return.
    (setf (invocation registry) nil)))
(defmethod clamsara.conditional-probe:registry-held-p ((registry registry))
  (not (null (or (invocation registry) (held registry)))))
(defun require-owner (registry owner)
  (unless (eq owner (held registry)) (error "Registry operation lacks writer exclusion")))
(defun require-batch (registry batch owner)
  (require-owner registry owner)
  (unless (and (batch-token-p batch) (eq (batch-token-registry batch) registry)
               (eq batch (batch registry)) (eq (batch-token-run batch) owner))
    (error "Stale finalizer batch")))

(defun root-plane (registry plane)
  (ecase plane (0 (referents registry)) (1 (callbacks registry))
          (2 (supports registry)) (3 (candidates registry))))
(defmacro with-root-borrow ((registry plane index token) &body body)
  `(progn
     (when (borrow-plane ,registry) (error "Nested registry borrow"))
     (when (= (borrow-epoch ,registry) (ash most-positive-fixnum -16))
       (error "Registry borrow generation exhausted"))
     (incf (borrow-epoch ,registry))
     (setf (borrow-plane ,registry) ,plane (borrow-index ,registry) ,index)
     (let ((,token (+ (ash (borrow-epoch ,registry) 16) (ash ,plane 8) ,index)))
       (unwind-protect (progn ,@body)
         (setf (borrow-plane ,registry) nil (borrow-index ,registry) nil)))))
(defun checked-root (registry token)
  (let ((epoch (ash token -16)) (plane (ldb (byte 8 8) token))
        (index (logand token 255)))
    (unless (and (= epoch (borrow-epoch registry))
                 (eql plane (borrow-plane registry)) (eql index (borrow-index registry)))
      (error "Expired registry root borrow"))
    (values (root-plane registry plane) index)))
(defmethod read-reference ((registry registry) token)
  (multiple-value-bind (plane index) (checked-root registry token) (aref plane index)))
(defmethod write-reference ((registry registry) token value)
  (multiple-value-bind (plane index) (checked-root registry token)
    (setf (aref plane index) value)))

(defmethod clamsara.conditional-probe:map-registry-roots ((registry registry) visitor state)
  (require-owner registry state)
  (dotimes (index (registration-count registry))
    (let ((phase (aref (states registry) index)))
      (unless (member phase '(:free :done :cancelled))
        (dolist (plane '(1 2))
          (with-root-borrow (registry plane index token)
            (visit-location visitor registry token state)))
        (when (member phase '(:frozen :pending :running))
          (with-root-borrow (registry 0 index token)
            (visit-location visitor registry token state))))))
  (values))

(defmethod clamsara.conditional-probe:open-finalizer-selection ((registry registry) state)
  (require-owner registry state)
  (when (member (batch-state registry) '(:open :frozen))
    (return-from clamsara.conditional-probe:open-finalizer-selection
      (values nil :refused :unsettled-finalizer-batch)))
  (let ((token (clamsara.conditional-probe:choice-batch state)))
    (unless (and (batch-token-p token) (eq (batch-token-registry token) registry)
                 (eq (batch-token-run token) state) (not (batch-token-used-p token)))
      (return-from clamsara.conditional-probe:open-finalizer-selection
        (values nil :refused :stale-run-token)))
    (setf (batch registry) token (batch-token-used-p token) t))
  (fill (selected registry) nil)
  (fill (candidates registry) nil)
  (fill (expected registry) nil)
  (setf (batch-state registry) :open)
  (values (batch registry) :ready nil))

(defmethod clamsara.conditional-probe:map-finalizer-registrations
    ((registry registry) visitor state)
  (require-owner registry state)
  (dotimes (index (registration-count registry))
    (when (eq (aref (states registry) index) :active)
      (with-root-borrow (registry 0 index token)
        (clamsara.conditional-probe:visit-finalizer-registration
         visitor registry (aref (tokens registry) index) registry token state))))
  (values))
(defmethod clamsara.conditional-probe:select-finalizer
    ((registry registry) batch token expected-value state)
  (require-batch registry batch state)
  (unless (eq (batch-state registry) :open) (error "Selection is not open"))
  (let ((index (registration-index registry token)))
    (unless (and (eq (aref (states registry) index) :active)
                 (eql expected-value (aref (referents registry) index)))
      (error "Changed finalizer registration"))
    (when (aref (selected registry) index)
      (unless (eql expected-value (aref (expected registry) index))
        (error "Inconsistent duplicate selection"))
      ;; The candidate may already have been relocated. Idempotence preserves
      ;; that corrected value instead of restoring the expected source bits.
      (return-from clamsara.conditional-probe:select-finalizer (values)))
    (setf (aref (selected registry) index) t
          (aref (expected registry) index) expected-value
          (aref (candidates registry) index) expected-value))
  (values))
(defmethod clamsara.conditional-probe:map-selected-finalizer-locations
    ((registry registry) batch visitor state)
  (require-batch registry batch state)
  (dotimes (index (registration-count registry))
    (when (aref (selected registry) index)
      (with-root-borrow (registry 3 index token)
        (visit-location visitor registry token state))))
  (values))
(defmethod clamsara.conditional-probe:freeze-finalizer-selection
    ((registry registry) batch state)
  (require-batch registry batch state)
  (when (member (batch-state registry) '(:frozen :published))
    (return-from clamsara.conditional-probe:freeze-finalizer-selection (values)))
  ;; Validate the entire batch before installing any strong frozen record.
  (dotimes (index (registration-count registry))
    (when (aref (selected registry) index)
      (unless (and (eq (aref (states registry) index) :active)
                   (eql (aref (expected registry) index) (aref (referents registry) index)))
        (error "Selected registry changed before freeze"))))
  (dotimes (index (registration-count registry))
    (when (aref (selected registry) index)
      (setf (aref (referents registry) index) (aref (candidates registry) index)
            (aref (states registry) index) :frozen)))
  (setf (batch-state registry) :frozen)
  (when (freeze-fault registry) (error "Injected exit after finalizer freeze"))
  (values))
(defmethod clamsara.conditional-probe:publish-finalizer-batch
    ((registry registry) batch state)
  (require-batch registry batch state)
  (when (eq (batch-state registry) :published)
    (return-from clamsara.conditional-probe:publish-finalizer-batch (values)))
  (unless (eq (batch-state registry) :frozen) (error "Unfrozen pending publication"))
  ;; Registry order is the queue; RUNNING is claimed before callback entry.
  (dotimes (index (registration-count registry))
    (when (aref (selected registry) index)
      (setf (aref (states registry) index) :pending)))
  (setf (batch-state registry) :published)
  (values))
(defmethod clamsara.conditional-probe:cancel-finalizer-selection
    ((registry registry) batch state)
  (require-batch registry batch state)
  (when (eq (batch-state registry) :cancelled)
    (return-from clamsara.conditional-probe:cancel-finalizer-selection (values)))
  (unless (eq (batch-state registry) :open) (error "Cannot cancel transferred finalizer custody"))
  (fill (selected registry) nil) (fill (candidates registry) nil)
  (setf (batch-state registry) :cancelled)
  (values))

(defun running-referent (registry token)
  (unless (eq (registry-status registry token) :running) (error "Callback does not own token"))
  (registration-referent registry token))
(defun drain-finalizers (registry context &optional (limit (capacity registry)))
  "Ordinary hosted executor. Referents stay rooted through nested collection."
  (when (clamsara.conditional-probe:registry-held-p registry)
    (return-from drain-finalizers (values 0 :held)))
  (let ((attempted 0))
    (dotimes (index (registration-count registry))
      (when (>= attempted limit) (return))
      (when (eq (aref (states registry) index) :pending)
        (setf (aref (states registry) index) :running)
        (incf attempted)
        (unwind-protect
             (handler-case
                 (clamsara.conditional-probe:run-finalizer
                  (aref (entries registry) index) registry (aref (tokens registry) index) context)
               (error () (incf (slot-value registry 'errors))))
          (unless (clamsara.conditional-probe:registry-held-p registry)
            (setf (aref (states registry) index) :done
                  (aref (referents registry) index) nil
                  (aref (callbacks registry) index) nil
                  (aref (supports registry) index) nil
                  (aref (entries registry) index) nil)))
        (when (clamsara.conditional-probe:registry-held-p registry) (return))))
    (values attempted (cond ((clamsara.conditional-probe:registry-held-p registry) :held)
                            ((plusp (pending-count registry)) :pending)
                            (t :complete)))))
