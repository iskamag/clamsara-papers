(defpackage #:clamsara.probe.metadata
  (:use #:cl #:clamsara.protocol-probe)
  (:import-from #:clamsara.probe.header-client
                #:header-node-model #:header-supported-p #:header-reference #:header-field)
  (:export #:header-marks #:make-header-marks
           #:dense-forwarding #:make-dense-forwarding))
(in-package #:clamsara.probe.metadata)

;;; This fact owns a reserved client header field, not a backing vector. All
;;; representation access goes through the client's public header operations.
;;; Its domain is the exact source/model pair, including future node-only
;;; allocations established by HEADER-NODE-MODEL's initialization contract.

(defclass header-marks (mark-fact)
  ((model :initarg :model :type object-model :reader header-model)
   (space :initarg :space :type allocated-space :reader header-space)
   (admitted :initform nil)))

(defun make-header-marks (model space)
  (make-instance 'header-marks :model model :space space))

(defmethod visit-allocation ((fact header-marks) space start extent object state)
  (declare (ignore space))
  (ecase state
    (:admit
     (unless (and (header-supported-p (header-model fact) object)
                  (= start (nth-value 0 (reference-start (header-model fact) object)))
                  (= extent (object-size (header-model fact) object)))
       (setf (slot-value fact 'admitted) nil)))
    (:clear (setf (header-field (header-model fact) object :mark) nil))))

(defmethod mark-fact-admitted-p ((fact header-marks) space model)
  (when (and (eq model (header-model fact)) (eq space (header-space fact))
             (typep model 'header-node-model) (not (model-read-only-p model)))
    (setf (slot-value fact 'admitted) t)
    (map-allocations space fact :admit)
    (slot-value fact 'admitted)))

(defmethod marks-cover-space-p ((fact header-marks) space)
  (mark-fact-admitted-p fact space (header-model fact)))

(defun marked-object (fact start)
  (unless (and (integerp start) (<= (space-base (header-space fact)) start)
               (< start (space-limit (header-space fact))))
    (error "Header mark query lies outside its admitted source domain"))
  (header-reference (header-model fact) start))

(defmethod marked-p ((fact header-marks) start)
  (header-field (header-model fact) (marked-object fact start) :mark))

(defmethod first-mark-p ((fact header-marks) start)
  (let ((object (marked-object fact start)))
    (unless (header-field (header-model fact) object :mark)
      (setf (header-field (header-model fact) object :mark) t)
      t)))

(defmethod clear-marks ((fact header-marks))
  (map-allocations (header-space fact) fact :clear))

;;; A second forwarding provider, with a dense address-indexed destination
;;; bank rather than FIXED-FORWARDING's open-addressed keys/values table. Its
;;; explicit cost is one general Lisp vector cell per eight source bytes.
;;; The copying action does not access either provider's representation.

(defclass dense-forwarding (forwarding-fact)
  ((base :initarg :base) (limit :initarg :limit)
   (destinations :initarg :destinations)))

(defun make-dense-forwarding (source)
  (make-instance 'dense-forwarding :base (space-base source) :limit (space-limit source)
                 :destinations (make-array (/ (- (space-limit source) (space-base source)) 8)
                                           :initial-element nil)))

(defun forwarding-index (fact start)
  (unless (and (integerp start) (<= (slot-value fact 'base) start)
               (< start (slot-value fact 'limit)) (zerop (mod start 8)))
    (error "Dense forwarding domain mismatch"))
  (/ (- start (slot-value fact 'base)) 8))

(defmethod forwarding-capacity ((fact dense-forwarding))
  (length (slot-value fact 'destinations)))
(defmethod forwarding-fact-admitted-p ((fact dense-forwarding) source model)
  (declare (ignore model))
  (and (<= (slot-value fact 'base) (space-base source))
       (<= (space-limit source) (slot-value fact 'limit))))
(defmethod forwarding-ref ((fact dense-forwarding) start)
  (let ((destination (aref (slot-value fact 'destinations) (forwarding-index fact start))))
    (values destination (not (null destination)))))
(defmethod record-forwarding ((fact dense-forwarding) start destination)
  (unless (and (integerp destination) (<= 0 destination))
    (error "Destination start must be a nonnegative integer"))
  (let ((index (forwarding-index fact start)))
    (when (aref (slot-value fact 'destinations) index)
      (error "Duplicate forwarding publication"))
    (setf (aref (slot-value fact 'destinations) index) destination)))
(defmethod clear-forwarding ((fact dense-forwarding))
  (fill (slot-value fact 'destinations) nil))
