;; title: time-matching-oracle
;; version: 1.0.0
;; summary: Hourly load vs. clean supply matching by location and attributes
;; description: Oracle contract for tracking and verifying hourly energy consumption
;;              matched against clean energy supply with location and attribute validation

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-timestamp (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-data-not-found (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-exists (err u105))

;; Minimum kwh value (0.001 kWh in micro units)
(define-constant min-kwh-value u1000)

;; Maximum kwh value (1 million kWh in micro units)
(define-constant max-kwh-value u1000000000000)

;; data vars
(define-data-var total-load-records uint u0)
(define-data-var total-supply-records uint u0)
(define-data-var oracle-paused bool false)

;; data maps
;; Load data: tracks energy consumption by location and hour
(define-map load-data
  { location: (string-ascii 50), timestamp: uint }
  { 
    kwh-consumed: uint,
    reporter: principal,
    stacks-block-height: uint,
    verified: bool
  }
)

;; Supply data: tracks clean energy generation by location and attributes
(define-map supply-data
  { location: (string-ascii 50), timestamp: uint, source-type: (string-ascii 30) }
  {
    kwh-generated: uint,
    reporter: principal,
    stacks-block-height: uint,
    verified: bool,
    carbon-intensity: uint
  }
)

;; Matching scores: calculated match between load and supply
(define-map matching-scores
  { location: (string-ascii 50), timestamp: uint }
  {
    total-load: uint,
    total-clean-supply: uint,
    match-percentage: uint,
    deficit: uint,
    surplus: uint,
    last-updated: uint
  }
)

;; Authorized reporters
(define-map authorized-reporters principal bool)

;; Location registry
(define-map registered-locations (string-ascii 50) { active: bool, registered-at: uint })

;; public functions

;; Initialize contract and set owner as authorized reporter
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-reporters contract-owner true))
  )
)

;; Add authorized reporter
(define-public (add-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-reporters reporter true))
  )
)

;; Remove authorized reporter
(define-public (remove-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-reporters reporter false))
  )
)

;; Register a new location
(define-public (register-location (location (string-ascii 50)))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-none (map-get? registered-locations location)) err-already-exists)
    (ok (map-set registered-locations location { active: true, registered-at: stacks-block-height }))
  )
)

;; Record hourly load (energy consumption)
(define-public (record-load (location (string-ascii 50)) (timestamp uint) (kwh-consumed uint))
  (begin
    (asserts! (not (var-get oracle-paused)) err-unauthorized)
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    (asserts! (and (>= kwh-consumed min-kwh-value) (<= kwh-consumed max-kwh-value)) err-invalid-amount)
    (asserts! (is-none (map-get? load-data { location: location, timestamp: timestamp })) err-already-exists)
    
    (map-set load-data
      { location: location, timestamp: timestamp }
      {
        kwh-consumed: kwh-consumed,
        reporter: tx-sender,
        stacks-block-height: stacks-block-height,
        verified: false
      }
    )
    
    (var-set total-load-records (+ (var-get total-load-records) u1))
    (ok true)
  )
)

;; Record clean energy supply
(define-public (record-supply 
    (location (string-ascii 50)) 
    (timestamp uint) 
    (source-type (string-ascii 30))
    (kwh-generated uint)
    (carbon-intensity uint)
  )
  (begin
    (asserts! (not (var-get oracle-paused)) err-unauthorized)
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    (asserts! (and (>= kwh-generated min-kwh-value) (<= kwh-generated max-kwh-value)) err-invalid-amount)
    
    (map-set supply-data
      { location: location, timestamp: timestamp, source-type: source-type }
      {
        kwh-generated: kwh-generated,
        reporter: tx-sender,
        stacks-block-height: stacks-block-height,
        verified: false,
        carbon-intensity: carbon-intensity
      }
    )
    
    (var-set total-supply-records (+ (var-get total-supply-records) u1))
    (ok true)
  )
)

;; Calculate and store matching score
(define-public (calculate-match (location (string-ascii 50)) (timestamp uint))
  (let
    (
      (load-info (unwrap! (map-get? load-data { location: location, timestamp: timestamp }) err-data-not-found))
      (total-load (get kwh-consumed load-info))
    )
    (ok (update-matching-score location timestamp total-load))
  )
)

;; Verify load data (can only be done by owner)
(define-public (verify-load (location (string-ascii 50)) (timestamp uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (load-info (unwrap! (map-get? load-data { location: location, timestamp: timestamp }) err-data-not-found))
      )
      (ok (map-set load-data
        { location: location, timestamp: timestamp }
        (merge load-info { verified: true })
      ))
    )
  )
)

;; Verify supply data (can only be done by owner)
(define-public (verify-supply (location (string-ascii 50)) (timestamp uint) (source-type (string-ascii 30)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (supply-info (unwrap! (map-get? supply-data { location: location, timestamp: timestamp, source-type: source-type }) err-data-not-found))
      )
      (ok (map-set supply-data
        { location: location, timestamp: timestamp, source-type: source-type }
        (merge supply-info { verified: true })
      ))
    )
  )
)

;; Pause oracle (emergency stop)
(define-public (pause-oracle)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set oracle-paused true))
  )
)

;; Unpause oracle
(define-public (unpause-oracle)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set oracle-paused false))
  )
)

;; read only functions

;; Get load data
(define-read-only (get-load (location (string-ascii 50)) (timestamp uint))
  (map-get? load-data { location: location, timestamp: timestamp })
)

;; Get supply data
(define-read-only (get-supply (location (string-ascii 50)) (timestamp uint) (source-type (string-ascii 30)))
  (map-get? supply-data { location: location, timestamp: timestamp, source-type: source-type })
)

;; Get matching score
(define-read-only (get-matching-score (location (string-ascii 50)) (timestamp uint))
  (map-get? matching-scores { location: location, timestamp: timestamp })
)

;; Check if reporter is authorized
(define-read-only (is-reporter-authorized (reporter principal))
  (default-to false (map-get? authorized-reporters reporter))
)

;; Get total records
(define-read-only (get-total-records)
  {
    load-records: (var-get total-load-records),
    supply-records: (var-get total-supply-records)
  }
)

;; Check if location is registered
(define-read-only (is-location-registered (location (string-ascii 50)))
  (match (map-get? registered-locations location)
    loc-info (get active loc-info)
    false
  )
)

;; Get oracle status
(define-read-only (get-oracle-status)
  {
    paused: (var-get oracle-paused),
    owner: contract-owner,
    total-load-records: (var-get total-load-records),
    total-supply-records: (var-get total-supply-records)
  }
)

;; private functions

;; Check if sender is authorized
(define-private (is-authorized (sender principal))
  (default-to false (map-get? authorized-reporters sender))
)

;; Update matching score
(define-private (update-matching-score (location (string-ascii 50)) (timestamp uint) (total-load uint))
  (let
    (
      ;; For simplicity, we assume clean supply is available - in production would aggregate all sources
      (total-supply u0)
      (deficit (if (> total-load total-supply) (- total-load total-supply) u0))
      (surplus (if (> total-supply total-load) (- total-supply total-load) u0))
      (match-pct (if (is-eq total-load u0) u0 (/ (* total-supply u100) total-load)))
    )
    (map-set matching-scores
      { location: location, timestamp: timestamp }
      {
        total-load: total-load,
        total-clean-supply: total-supply,
        match-percentage: match-pct,
        deficit: deficit,
        surplus: surplus,
        last-updated: stacks-block-height
      }
    )
    true
  )
)

