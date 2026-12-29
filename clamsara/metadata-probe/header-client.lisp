(defpackage #:clamsara.probe.header-client
  (:use #:cl #:clamsara.protocol-probe)
  (:export #:header-node-model #:make-model #:header-supported-p #:header-reference
           #:header-field))
(in-package #:clamsara.probe.header-client)

;;; A client representation extension, not a collector inspecting WORD-MODEL.
;;; The existing first node header word contains a payload byte count. This
;;; model reserves bit 30 of that word for the collector, bounds the remaining
;;; count to 30 bits, and admits nodes only. It adds no header word or side
;;; object mirror. The inherited second header word remains the reference count.

(defconstant +mark-bit+ (ash 1 30))
(defconstant +payload-mask+ (1- +mark-bit+))

(defclass header-node-model (clamsara.probe.words:word-model) ())

(defun make-model (&optional (bytes 32768))
  (assert (and (plusp bytes) (zerop (mod bytes 8))))
  (make-instance 'header-node-model
                 :words (make-array (/ bytes 8) :initial-element nil)))

(defgeneric header-supported-p (model object))
(defgeneric header-reference (model start))
(defgeneric header-field (model object field))
(defgeneric (setf header-field) (value model object field))

(defmethod initialize-object :before
    ((model header-node-model) start kind references payload)
  (declare (ignore start references))
  (unless (and (eq kind :node) (integerp payload) (<= 0 payload +payload-mask+))
    (error "Header-mark client admits only nodes with a 30-bit payload count")))

(defmethod header-supported-p ((model header-node-model) object)
  (and (integerp object) (<= 0 object) (= (logand object 7) 1)
       (let* ((start (logand object -8))
              (words (slot-value model 'clamsara.probe.words::words)))
         (and (< (+ start 8) (* 8 (length words)))
              (let ((payload (clamsara.probe.words::word-at model start))
                    (references (clamsara.probe.words::word-at model (+ start 8))))
                (and (integerp payload) (<= 0 payload (1- (* 2 +mark-bit+)))
                     (integerp references) (<= 0 references)
                     (<= (+ start 16 (* 8 references)
                            (* 8 (ceiling (logand payload +payload-mask+) 8)))
                         (* 8 (length words)))))))))

(defmethod header-field ((model header-node-model) object field)
  (unless (header-supported-p model object) (error "Object has no admitted header"))
  (let* ((start (logand object -8))
         (word (clamsara.probe.words::word-at model start)))
    (ecase field
      (:mark (logbitp 30 word))
      (:payload-bytes (logand word +payload-mask+))
      (:reference-count (clamsara.probe.words::word-at model (+ start 8))))))

(defmethod header-reference ((model header-node-model) start)
  ;; The caller supplies an allocated start in its admitted node-only domain.
  ;; Encoding knowledge stays here; the fact need not rediscover membership.
  (unless (and (integerp start) (<= 0 start) (zerop (mod start 8)))
    (error "Invalid header start"))
  (let ((object (logior start 1)))
    (unless (header-supported-p model object) (error "Start has no admitted header"))
    object))

(defmethod (setf header-field) (value (model header-node-model) object field)
  (unless (and (eq field :mark) (header-supported-p model object))
    (error "Only the admitted mark field is collector-writable"))
  (note-model-write model)
  (let ((start (logand object -8)))
    (setf (clamsara.probe.words::word-at model start)
          (if value
              (logior +mark-bit+ (clamsara.probe.words::word-at model start))
              (logand +payload-mask+ (clamsara.probe.words::word-at model start)))))
  value)

(defmethod object-size ((model header-node-model) object)
  ;; The reserved collector bit must never become a billion-byte payload.
  (unless (header-supported-p model object) (error "Invalid header-node object"))
  (* 8 (ceiling (+ 16 (* 8 (header-field model object :reference-count))
                     (header-field model object :payload-bytes)) 8)))
