;; LocateX Emergency Locator System
;; Blockchain-based emergency coordination and rescue system

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED (err u102))
(define-constant ERR-INVALID-COORDINATES (err u103))
(define-constant ERR-EMERGENCY-CLOSED (err u104))
(define-constant ERR-ALREADY-RESPONDER (err u105))
(define-constant ERR-NOT-RESPONDER (err u106))
(define-constant ERR-EMERGENCY-ASSIGNED (err u107))
(define-constant ERR-INVALID-STATUS (err u108))
(define-constant ERR-RESPONDER-NOT-ACTIVE (err u109))
(define-constant ERR-INVALID-EMERGENCY-TYPE (err u110))

;; Emergency status constants
(define-constant STATUS-REPORTED "reported")
(define-constant STATUS-ASSIGNED "assigned")
(define-constant STATUS-EN-ROUTE "en-route")
(define-constant STATUS-ON-SCENE "on-scene")
(define-constant STATUS-COMPLETED "completed")
(define-constant STATUS-CANCELLED "cancelled")

;; Emergency type constants
(define-constant TYPE-MEDICAL "medical")
(define-constant TYPE-FIRE "fire")
(define-constant TYPE-ACCIDENT "accident")
(define-constant TYPE-NATURAL-DISASTER "natural-disaster")
(define-constant TYPE-SEARCH-RESCUE "search-rescue")
(define-constant TYPE-OTHER "other")

;; Data variables
(define-data-var emergency-counter uint u0)
(define-data-var responder-counter uint u0)
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var system-active bool true)

;; Emergency report data structure
(define-map emergencies
  { emergency-id: uint }
  {
    reporter: principal,
    latitude: int,
    longitude: int,
    emergency-type: (string-ascii 50),
    description: (string-ascii 500),
    timestamp: uint,
    status: (string-ascii 20),
    responder: (optional principal),
    verified: bool,
    priority-level: uint,
    response-time: (optional uint)
  }
)

;; Responder profile data structure
(define-map responders
  { responder: principal }
  {
    name: (string-ascii 100),
    certification: (string-ascii 100),
    specialization: (string-ascii 100),
    reputation-score: uint,
    total-responses: uint,
    successful-responses: uint,
    verified: bool,
    active: bool,
    registration-timestamp: uint
  }
)

;; Emergency assignment tracking
(define-map emergency-assignments
  { emergency-id: uint }
  {
    responder: principal,
    assignment-timestamp: uint,
    acceptance-timestamp: (optional uint)
  }
)

;; Coordinate verification tracking
(define-map coordinate-verifications
  { emergency-id: uint }
  {
    verifier: principal,
    verified-timestamp: uint,
    accuracy-rating: uint
  }
)

;; Reporter history tracking
(define-map reporter-stats
  { reporter: principal }
  {
    total-reports: uint,
    verified-reports: uint,
    false-reports: uint,
    reputation: uint
  }
)

;; Active emergency list for quick lookup
(define-map active-emergencies
  { emergency-id: uint }
  { active: bool }
)

;; Helper function to validate coordinates (basic bounds checking)
(define-private (is-valid-coordinates (lat int) (lon int))
  (and
    (>= lat -90000000) ;; -90 degrees * 1000000 for precision
    (<= lat 90000000)  ;; 90 degrees * 1000000
    (>= lon -180000000) ;; -180 degrees * 1000000
    (<= lon 180000000)  ;; 180 degrees * 1000000
  )
)

;; Helper function to validate emergency type
(define-private (is-valid-emergency-type (emergency-type (string-ascii 50)))
  (or
    (is-eq emergency-type TYPE-MEDICAL)
    (is-eq emergency-type TYPE-FIRE)
    (is-eq emergency-type TYPE-ACCIDENT)
    (is-eq emergency-type TYPE-NATURAL-DISASTER)
    (is-eq emergency-type TYPE-SEARCH-RESCUE)
    (is-eq emergency-type TYPE-OTHER)
  )
)

;; Helper function to validate status
(define-private (is-valid-status (status (string-ascii 20)))
  (or
    (is-eq status STATUS-REPORTED)
    (is-eq status STATUS-ASSIGNED)
    (is-eq status STATUS-EN-ROUTE)
    (is-eq status STATUS-ON-SCENE)
    (is-eq status STATUS-COMPLETED)
    (is-eq status STATUS-CANCELLED)
  )
)

;; Helper function to calculate priority based on emergency type
(define-private (calculate-priority (emergency-type (string-ascii 50)))
  (if (is-eq emergency-type TYPE-MEDICAL)
    u5 ;; Highest priority
    (if (is-eq emergency-type TYPE-FIRE)
      u4
      (if (is-eq emergency-type TYPE-ACCIDENT)
        u3
        (if (is-eq emergency-type TYPE-SEARCH-RESCUE)
          u3
          (if (is-eq emergency-type TYPE-NATURAL-DISASTER)
            u2
            u1 ;; Other - lowest priority
          )
        )
      )
    )
  )
)

;; Helper function to update reporter statistics
(define-private (update-reporter-stats (reporter principal) (verified bool))
  (let (
    (current-stats (default-to 
      { total-reports: u0, verified-reports: u0, false-reports: u0, reputation: u100 }
      (map-get? reporter-stats { reporter: reporter })
    ))
  )
    (map-set reporter-stats
      { reporter: reporter }
      {
        total-reports: (+ (get total-reports current-stats) u1),
        verified-reports: (if verified 
          (+ (get verified-reports current-stats) u1)
          (get verified-reports current-stats)
        ),
        false-reports: (if (not verified)
          (+ (get false-reports current-stats) u1)
          (get false-reports current-stats)
        ),
        reputation: (if verified
          (let ((new-rep (+ (get reputation current-stats) u10)))
            (if (> new-rep u1000) u1000 new-rep)
          )
          (let ((new-rep (- (get reputation current-stats) u20)))
            (if (< new-rep u0) u0 new-rep)
          )
        )
      }
    )
  )
)

;; Public function: Submit emergency report
(define-public (submit-emergency 
    (latitude int) 
    (longitude int) 
    (emergency-type (string-ascii 50))
    (description (string-ascii 500))
  )
  (let (
    (emergency-id (+ (var-get emergency-counter) u1))
    (current-time stacks-block-height)
  )
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-valid-coordinates latitude longitude) ERR-INVALID-COORDINATES)
    (asserts! (is-valid-emergency-type emergency-type) ERR-INVALID-EMERGENCY-TYPE)
    
    ;; Create emergency record
    (map-set emergencies
      { emergency-id: emergency-id }
      {
        reporter: tx-sender,
        latitude: latitude,
        longitude: longitude,
        emergency-type: emergency-type,
        description: description,
        timestamp: current-time,
        status: STATUS-REPORTED,
        responder: none,
        verified: false,
        priority-level: (calculate-priority emergency-type),
        response-time: none
      }
    )
    
    ;; Add to active emergencies
    (map-set active-emergencies { emergency-id: emergency-id } { active: true })
    
    ;; Update counter
    (var-set emergency-counter emergency-id)
    
    ;; Update reporter stats
    (update-reporter-stats tx-sender false)
    
    (ok emergency-id)
  )
)

;; Public function: Register as emergency responder
(define-public (register-responder 
    (name (string-ascii 100))
    (certification (string-ascii 100))
    (specialization (string-ascii 100))
  )
  (let (
    (current-time stacks-block-height)
  )
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? responders { responder: tx-sender })) ERR-ALREADY-RESPONDER)
    
    (map-set responders
      { responder: tx-sender }
      {
        name: name,
        certification: certification,
        specialization: specialization,
        reputation-score: u100,
        total-responses: u0,
        successful-responses: u0,
        verified: false,
        active: true,
        registration-timestamp: current-time
      }
    )
    
    (var-set responder-counter (+ (var-get responder-counter) u1))
    (ok true)
  )
)

;; Public function: Accept emergency assignment
(define-public (accept-emergency (emergency-id uint))
  (let (
    (emergency (unwrap! (map-get? emergencies { emergency-id: emergency-id }) ERR-NOT-FOUND))
    (responder-profile (unwrap! (map-get? responders { responder: tx-sender }) ERR-NOT-RESPONDER))
    (current-time stacks-block-height)
  )
    (asserts! (get active responder-profile) ERR-RESPONDER-NOT-ACTIVE)
    (asserts! (is-eq (get status emergency) STATUS-REPORTED) ERR-EMERGENCY-ASSIGNED)
    (asserts! (is-some (map-get? active-emergencies { emergency-id: emergency-id })) ERR-EMERGENCY-CLOSED)
    
    ;; Update emergency with responder assignment
    (map-set emergencies
      { emergency-id: emergency-id }
      (merge emergency {
        status: STATUS-ASSIGNED,
        responder: (some tx-sender)
      })
    )
    
    ;; Create assignment record
    (map-set emergency-assignments
      { emergency-id: emergency-id }
      {
        responder: tx-sender,
        assignment-timestamp: current-time,
        acceptance-timestamp: (some current-time)
      }
    )
    
    (ok true)
  )
)

;; Public function: Update emergency status
(define-public (update-emergency-status (emergency-id uint) (new-status (string-ascii 20)))
  (let (
    (emergency (unwrap! (map-get? emergencies { emergency-id: emergency-id }) ERR-NOT-FOUND))
    (assignment (map-get? emergency-assignments { emergency-id: emergency-id }))
    (current-time stacks-block-height)
  )
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    
    ;; Check authorization (reporter or assigned responder can update)
    (asserts! 
      (or 
        (is-eq tx-sender (get reporter emergency))
        (is-eq (some tx-sender) (get responder emergency))
        (is-eq tx-sender (var-get contract-admin))
      )
      ERR-UNAUTHORIZED
    )
    
    ;; Update emergency status
    (map-set emergencies
      { emergency-id: emergency-id }
      (merge emergency {
        status: new-status,
        response-time: (if (is-eq new-status STATUS-COMPLETED)
          (some (- current-time (get timestamp emergency)))
          (get response-time emergency)
        )
      })
    )
    
    ;; Remove from active emergencies if completed or cancelled
    (if (or (is-eq new-status STATUS-COMPLETED) (is-eq new-status STATUS-CANCELLED))
      (map-delete active-emergencies { emergency-id: emergency-id })
      true
    )
    
    ;; Update responder stats if completed successfully
    (if (and 
        (is-eq new-status STATUS-COMPLETED)
        (is-some (get responder emergency))
      )
      (let (
        (responder-principal (unwrap-panic (get responder emergency)))
        (current-responder-stats (unwrap-panic (map-get? responders { responder: responder-principal })))
      )
        (map-set responders
          { responder: responder-principal }
          (merge current-responder-stats {
            total-responses: (+ (get total-responses current-responder-stats) u1),
            successful-responses: (+ (get successful-responses current-responder-stats) u1),
            reputation-score: (let ((new-score (+ (get reputation-score current-responder-stats) u25)))
              (if (> new-score u1000) u1000 new-score)
            )
          })
        )
      )
      true
    )
    
    (ok true)
  )
)

;; Public function: Verify emergency coordinates
(define-public (verify-coordinates (emergency-id uint) (accuracy-rating uint))
  (let (
    (emergency (unwrap! (map-get? emergencies { emergency-id: emergency-id }) ERR-NOT-FOUND))
    (responder-profile (unwrap! (map-get? responders { responder: tx-sender }) ERR-NOT-RESPONDER))
    (current-time stacks-block-height)
  )
    (asserts! (get verified responder-profile) ERR-UNAUTHORIZED)
    (asserts! (and (>= accuracy-rating u1) (<= accuracy-rating u10)) ERR-INVALID-COORDINATES)
    
    ;; Update emergency as verified
    (map-set emergencies
      { emergency-id: emergency-id }
      (merge emergency { verified: true })
    )
    
    ;; Create verification record
    (map-set coordinate-verifications
      { emergency-id: emergency-id }
      {
        verifier: tx-sender,
        verified-timestamp: current-time,
        accuracy-rating: accuracy-rating
      }
    )
    
    ;; Update reporter stats positively
    (update-reporter-stats (get reporter emergency) true)
    
    (ok true)
  )
)

;; Public function: Complete emergency (mark as resolved)
(define-public (complete-emergency (emergency-id uint) (resolution-notes (string-ascii 500)))
  (let (
    (emergency (unwrap! (map-get? emergencies { emergency-id: emergency-id }) ERR-NOT-FOUND))
  )
    (asserts! 
      (or 
        (is-eq tx-sender (get reporter emergency))
        (is-eq (some tx-sender) (get responder emergency))
        (is-eq tx-sender (var-get contract-admin))
      )
      ERR-UNAUTHORIZED
    )
    
    (try! (update-emergency-status emergency-id STATUS-COMPLETED))
    (ok true)
  )
)

;; Admin function: Verify responder
(define-public (verify-responder (responder-principal principal))
  (let (
    (responder-profile (unwrap! (map-get? responders { responder: responder-principal }) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-OWNER-ONLY)
    
    (map-set responders
      { responder: responder-principal }
      (merge responder-profile { verified: true })
    )
    
    (ok true)
  )
)

;; Admin function: Toggle system active status
(define-public (toggle-system-status)
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-OWNER-ONLY)
    (var-set system-active (not (var-get system-active)))
    (ok (var-get system-active))
  )
)

;; Read-only function: Get emergency details
(define-read-only (get-emergency (emergency-id uint))
  (map-get? emergencies { emergency-id: emergency-id })
)

;; Read-only function: Get responder profile
(define-read-only (get-responder (responder-principal principal))
  (map-get? responders { responder: responder-principal })
)

;; Read-only function: Get emergency count
(define-read-only (get-emergency-count)
  (var-get emergency-counter)
)

;; Read-only function: Get responder count
(define-read-only (get-responder-count)
  (var-get responder-counter)
)

;; Read-only function: Get emergency assignment
(define-read-only (get-emergency-assignment (emergency-id uint))
  (map-get? emergency-assignments { emergency-id: emergency-id })
)

;; Read-only function: Get coordinate verification
(define-read-only (get-coordinate-verification (emergency-id uint))
  (map-get? coordinate-verifications { emergency-id: emergency-id })
)

;; Read-only function: Get reporter statistics
(define-read-only (get-reporter-stats (reporter-principal principal))
  (map-get? reporter-stats { reporter: reporter-principal })
)

;; Read-only function: Check if emergency is active
(define-read-only (is-emergency-active (emergency-id uint))
  (is-some (map-get? active-emergencies { emergency-id: emergency-id }))
)

;; Read-only function: Get system status
(define-read-only (get-system-status)
  {
    active: (var-get system-active),
    total-emergencies: (var-get emergency-counter),
    total-responders: (var-get responder-counter),
    admin: (var-get contract-admin)
  }
)

;; title: emergency-locator
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

