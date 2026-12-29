(in-package #:clamsara.protocol-probe)

;; The driver and all owner implementations come from the actual probe source.
(defun closure-drive (liveness choice)
  (drive-precise liveness choice))
