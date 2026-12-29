(defpackage #:clamsara.allocation-probe.clients
  (:use #:cl)
  (:import-from #:clamsara.allocation-probe
    #:representation-model #:client-backend #:make-record-client #:make-word-client
    #:allocation-layout #:initialize-representation #:copy-layout #:copy-representation
    #:discard-private-representation #:retire-published-representation
    #:claim-size #:check-claim #:request-kind #:request-count #:request-payload #:request-roots
    #:logical-payload #:copy-expanded-p #:current-reference-fields #:contract-fault
    #:canonical-storage-interval)
  (:import-from #:clamsara.protocol-probe
    #:root-set #:root-values #:read-reference #:initialize-object #:copy-object
    #:retire-object #:object-size #:reference-start #:rebuild-reference))
(in-package #:clamsara.allocation-probe.clients)

;;; These are client-owned ABI extensions, not allocation inventories. Both
;;; formats add a genuine trailing eight-byte copy descriptor to a v1 node.
;;; A v2 node has the same logical payload and fields; copying v2 is size-stable.
;;; Pairs remain headerless and retain their original reference flavor.

(defconstant +expanded-bit+ (ash 1 30))
(defconstant +copy-descriptor+ #x434f505956320001)
(defclass expanding-word-model (clamsara.probe.words:word-model) ())
(defclass record-client (representation-model) ())
(defclass word-client (representation-model) ())
(defun make-record-client ()
  (make-instance 'record-client :backend (clamsara.probe.records:make-model)))
(defun make-word-client (&optional (bytes 32768))
  (make-instance 'word-client :backend
                 (make-instance 'expanding-word-model :words (make-array (/ bytes 8) :initial-element nil))))

(defun node-p (reference) (not (zerop (logand reference 7))))
(defun word (backend address) (clamsara.probe.words::word-at backend address))
(defun (setf word) (value backend address)
  (setf (clamsara.probe.words::word-at backend address) value))
(defun record (backend reference) (clamsara.probe.records::record-at backend reference))
(defmethod canonical-storage-interval ((model record-client) base limit)
  (let ((backend (client-backend model)))
    (unless (typep backend 'clamsara.probe.records:record-model) (contract-fault :wrong-client-backend))
    ;; One actual address-index table is this record ABI's coordinate space.
    ;; Wrappers sharing it must share cold physical authority admission too.
    (values (slot-value backend 'clamsara.probe.records::records) base limit)))
(defmethod canonical-storage-interval ((model word-client) base limit)
  (let* ((backend (client-backend model))
         (words (and (typep backend 'expanding-word-model)
                     (slot-value backend 'clamsara.probe.words::words))))
    (unless words (contract-fault :wrong-client-backend))
    (unless (and (vectorp words) (eq (array-element-type words) t)
                 (integerp base) (integerp limit) (<= 0 base) (< base limit)
                 (<= limit (* 8 (length words))))
      (contract-fault :backing-range))
    ;; Normalize every displaced view to its stable root array and byte index.
    ;; Fixed displacement/length is an admitted backing-lifetime requirement.
    (loop with displacement = 0
          do (multiple-value-bind (parent offset) (array-displacement words)
               (unless parent
                 (when (adjustable-array-p words) (contract-fault :unstable-backing))
                 (return (values words (+ base displacement) (+ limit displacement))))
               (unless (<= (+ offset (array-total-size words)) (array-total-size parent))
                 (contract-fault :backing-range))
               (incf displacement (* 8 offset))
               (setf words parent)))))
(defun physical-payload-bytes (backend reference)
  (logandc2 (word backend (logand reference -8)) +expanded-bit+))
(defmethod object-size ((backend expanding-word-model) reference)
  (if (node-p reference)
      (+ 16 (* 8 (word backend (+ (logand reference -8) 8)))
         (physical-payload-bytes backend reference))
      16))
(defmethod copy-expanded-p ((model record-client) reference)
  (eq (aref (record (client-backend model) reference) 0) :expanded-node))
(defmethod copy-expanded-p ((model word-client) reference)
  (and (node-p reference)
       (logtest +expanded-bit+ (word (client-backend model) (logand reference -8)))))

;;; Entry domain: immutable bounded scalar shape, one stable root-set with
;;; exactly COUNT initialized reference inputs, and an uninterrupted protected
;;; interval. There is no refill, safepoint, or borrowed untracked initializer.
(defmethod allocation-layout ((model representation-model) request)
  (declare (ignore model))
  (unless (typep request 'clamsara.allocation-probe::shape-request)
    (contract-fault :malformed-request))
  (let ((kind (request-kind request)) (count (request-count request))
        (payload (request-payload request)) (roots (request-roots request)))
    (unless (and (typep count '(integer 0 255))
                 (typep payload '(integer 0 256))
                 (typep roots 'root-set) (= count (length (root-values roots))))
      (return-from allocation-layout (values nil nil nil :refused :input-shape)))
    (case kind
      (:pair (if (and (= count 2) (zerop payload))
                 (values 16 16 0 :ready nil)
                 (values nil nil nil :refused :pair-shape)))
      (:node (if (zerop (mod payload 8))
                 (values (+ 16 (* 8 count) payload) 32 16 :ready nil)
                 (values nil nil nil :refused :word-payload-shape)))
      (otherwise (values nil nil nil :refused :kind)))))
(defun initializer-references (request)
  ;; Host list allocation belongs to these simulation clients, and is charged.
  ;; Reload after reservation, not an earlier cached copy of managed values.
  (loop for index below (request-count request)
        collect (read-reference (request-roots request) index)))
(defun payload-byte (index) (mod (+ 73 index) 256))
(defmethod initialize-representation ((model record-client) request start state)
  (check-claim model start state)
  (let* ((backend (client-backend model))
         (reference (initialize-object backend start (request-kind request)
                                       (initializer-references request) (request-payload request)))
         (payload (aref (record backend reference) 2)))
    (dotimes (index (length payload)) (setf (aref payload index) (payload-byte index)))
    reference))
(defmethod initialize-representation ((model word-client) request start state)
  (check-claim model start state)
  (let* ((backend (client-backend model))
         (reference (initialize-object backend start (request-kind request)
                                       (initializer-references request) (request-payload request)))
         (begin (+ start 16 (* 8 (request-count request)))))
    (when (eq (request-kind request) :node)
      (loop for offset below (request-payload request) by 8
            do (setf (word backend (+ begin offset))
                     (loop for byte below 8 sum (ash (payload-byte (+ offset byte)) (* 8 byte))))))
    reference))

(defmethod copy-layout ((model representation-model) source)
  (let ((size (object-size (client-backend model) source)))
    (if (node-p source)
        (values (+ size (if (copy-expanded-p model source) 0 8)) 32 16 :ready nil)
        (values size 16 0 :ready nil))))
(defmethod copy-representation ((model record-client) source destination state)
  (check-claim model destination state)
  (let* ((backend (client-backend model))
         (reference (copy-object backend source destination)))
    (when (and (node-p source) (not (copy-expanded-p model source)))
      (let* ((copy (record backend reference)) (old (aref copy 2))
             (new (make-array (+ (length old) 8))))
        (replace new old)
        (dotimes (index 8)
          (setf (aref new (+ (length old) index)) (ldb (byte 8 (* 8 index)) +copy-descriptor+)))
        (setf (aref copy 0) :expanded-node (aref copy 2) new)))
    reference))
(defmethod copy-representation ((model word-client) source destination state)
  (check-claim model destination state)
  (let* ((backend (client-backend model))
         (size (object-size backend source))
         (reference (copy-object backend source destination)))
    (when (and (node-p source) (not (copy-expanded-p model source)))
      (setf (word backend destination)
            (logior +expanded-bit+ (+ (physical-payload-bytes backend source) 8))
            (word backend (+ destination size)) +copy-descriptor+))
    reference))

(defmethod discard-private-representation ((model record-client) start state)
  (check-claim model start state t)
  ;; This client owns its address index, including entries created before a
  ;; partial initializer failed. Cleanup does not decode an incomplete record.
  (remhash start (slot-value (client-backend model) 'clamsara.probe.records::records))
  (values))
(defmethod discard-private-representation ((model word-client) start state)
  (check-claim model start state t)
  ;; Clear the exact reserved extent without trusting a partial header.
  (loop for address from start below (+ start (claim-size state)) by 8
        do (setf (word (client-backend model) address) nil))
  (values))
(defmethod retire-published-representation ((model representation-model) reference state)
  (declare (ignore state))
  (retire-object (client-backend model) reference)
  (values))

(defmethod logical-payload ((model record-client) reference)
  (let* ((payload (aref (record (client-backend model) reference) 2))
         (length (- (length payload) (if (copy-expanded-p model reference) 8 0))))
    (subseq payload 0 length)))
(defmethod logical-payload ((model word-client) reference)
  (unless (node-p reference) (return-from logical-payload #()))
  (let* ((backend (client-backend model)) (start (logand reference -8))
         (length (- (physical-payload-bytes backend reference)
                    (if (copy-expanded-p model reference) 8 0)))
         (begin (+ start 16 (* 8 (word backend (+ start 8)))))
         (payload (make-array length)))
    (dotimes (index length payload)
      (setf (aref payload index)
            (ldb (byte 8 (* 8 (mod index 8))) (word backend (+ begin (* 8 (floor index 8)))))))))
(defmethod current-reference-fields ((model record-client) reference)
  (copy-seq (aref (record (client-backend model) reference) 1)))
(defmethod current-reference-fields ((model word-client) reference)
  (let* ((backend (client-backend model)) (start (logand reference -8))
         (count (if (node-p reference) (word backend (+ start 8)) 2))
         (begin (+ start (if (node-p reference) 16 0))))
    (coerce (loop for index below count collect (word backend (+ begin (* 8 index)))) 'vector)))

;;; Observations below are client test tooling, not allocation protocol state.
(defun descriptor-value (model reference)
  (unless (copy-expanded-p model reference) (return-from descriptor-value nil))
  (etypecase model
    (record-client
     (let* ((payload (aref (record (client-backend model) reference) 2))
            (begin (- (length payload) 8)))
       (loop for index below 8 sum (ash (aref payload (+ begin index)) (* 8 index)))))
    (word-client
     (word (client-backend model)
           (+ (logand reference -8) (- (object-size (client-backend model) reference) 8))))))
(defun representation-snapshot (model reference)
  (etypecase model
    (record-client
     (let ((record (record (client-backend model) reference)))
       (list (aref record 0) (copy-seq (aref record 1)) (copy-seq (aref record 2)))))
    (word-client
     (let ((start (logand reference -8)) (backend (client-backend model)))
       (coerce (loop for offset below (object-size backend reference) by 8
                     collect (word backend (+ start offset))) 'vector)))))
(defun private-empty-p (model start size)
  (etypecase model
    (record-client
     (not (nth-value 1 (gethash start (slot-value (client-backend model) 'clamsara.probe.records::records)))))
    (word-client
     (loop for address from start below (+ start size) by 8
           always (null (word (client-backend model) address))))))
