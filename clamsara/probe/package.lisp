(defpackage #:clamsara.protocol-probe
  (:use #:cl)
  (:export
   #:component #:cold-component-graph #:object-model #:model-write-count
   #:model-read-only-p #:note-model-write #:object-size #:object-alignment
   #:model-maximum-alignment
   #:reference-start #:rebuild-reference #:initialize-object #:copy-object
   #:retire-object #:map-object-locations #:read-reference #:write-reference
   #:visit-location #:representation-header-bytes
   #:allocated-space #:make-space #:space-base #:space-limit
   #:space-count #:space-capacity #:space-allocated-p #:space-overlap-p
   #:space-object-at #:space-extent-at #:space-reservation-bound
   #:publish-allocation #:release-allocation
   #:map-allocations #:visit-allocation #:space-held-p #:acquire-space #:release-space
   #:allocator #:allocator-space #:monotonic-allocator #:padded-allocator
   #:first-fit-allocator #:reserve-extent #:frontier-capable-p
   #:frontier-origin #:frontier-next #:copy-demand-bound #:reset-empty-allocator
   #:allocator-remaining-bytes
   #:root-set #:make-roots #:root-values #:root-write-count #:roots-writable-p
   #:map-entry-locations #:precise-liveness #:reclamation #:copying-action
   #:sweeping-action #:forwarding-fact #:fixed-forwarding #:make-forwarding
   #:forwarding-capacity #:forwarding-fact-admitted-p
   #:forwarding-ref #:record-forwarding #:clear-forwarding
   #:mark-fact #:marks #:marked-p #:first-mark-p #:mark-object #:clear-marks
   #:marks-cover-space-p #:mark-fact-admitted-p
   #:bit-marks #:byte-marks #:make-marks #:bounded-work #:make-work
   #:work-capacity #:work-peak #:collection-choice #:make-choice
   #:choice-phase #:choice-component-count #:choice-action #:action-work-storage
   #:action-mark-storage #:action-destination #:collect-choice #:drive-precise
   #:trace-reference #:next-scan-object #:probe-refusal #:allocate-in-space))
