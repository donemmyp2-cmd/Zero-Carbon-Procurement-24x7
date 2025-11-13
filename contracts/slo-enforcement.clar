;; title: slo-enforcement
;; version: 1.0.0
;; summary: SLOs for % hourly coverage and penalties for deficits
;; description: Service Level Objective enforcement contract for clean energy
;;              coverage targets with automated penalty calculation

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-percentage (err u303))
(define-constant err-invalid-penalty (err u304))
(define-constant err-already-exists (err u305))
(define-constant err-insufficient-funds (err u306))
(define-constant err-no-deficit (err u307))
(define-constant err-already-settled (err u308))

;; Percentage precision (100 = 100%)
(define-constant percentage-precision u100)

;; Maximum penalty rate (1000 STX per deficit unit)
(define-constant max-penalty-rate u1000000000)

;; Minimum target percentage (50%)
(define-constant min-target-percentage u50)

;; data vars
(define-data-var total-entities uint u0)
(define-data-var total-violations uint u0)
(define-data-var total-penalties-collected uint u0)
(define-data-var enforcement-paused bool false)

;; data maps

;; Entity SLO targets
(define-map slo-targets
  { entity-id: principal }
  {
    target-percentage: uint,
    penalty-rate: uint,
    active: bool,
    created-at: uint,
    updated-at: uint
  }
)

;; Compliance records by period
(define-map compliance-records
  { entity-id: principal, period: uint }
  {
    total-load: uint,
    clean-supply: uint,
    coverage-percentage: uint,
    deficit: uint,
    compliant: bool,
    recorded-at: uint
  }
)

;; Violation records
(define-map violations
  { entity-id: principal, period: uint }
  {
    deficit-amount: uint,
    penalty-amount: uint,
    penalty-paid: bool,
    recorded-at: uint,
    settled-at: uint
  }
)

;; Entity deposits for penalty payment
(define-map entity-deposits
  { entity-id: principal }
  { balance: uint }
)

;; Authorized auditors
(define-map authorized-auditors principal bool)

;; Period status
(define-map period-status
  { entity-id: principal, period: uint }
  { finalized: bool, finalized-at: uint }
)

;; public functions

;; Initialize contract
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-auditors contract-owner true)
    (ok true)
  )
)

;; Add authorized auditor
(define-public (add-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-auditors auditor true))
  )
)

;; Remove authorized auditor
(define-public (remove-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-auditors auditor false))
  )
)

;; Set SLO target for an entity
(define-public (set-target
    (entity-id principal)
    (target-percentage uint)
    (penalty-rate uint)
  )
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender entity-id)) err-unauthorized)
    (asserts! (and (>= target-percentage min-target-percentage) (<= target-percentage percentage-precision)) err-invalid-percentage)
    (asserts! (<= penalty-rate max-penalty-rate) err-invalid-penalty)
    
    (let
      (
        (existing (map-get? slo-targets { entity-id: entity-id }))
      )
      (map-set slo-targets
        { entity-id: entity-id }
        {
          target-percentage: target-percentage,
          penalty-rate: penalty-rate,
          active: true,
          created-at: (if (is-none existing) stacks-block-height (get created-at (unwrap-panic existing))),
          updated-at: stacks-block-height
        }
      )
      
      (if (is-none existing)
        (var-set total-entities (+ (var-get total-entities) u1))
        true
      )
      
      (ok true)
    )
  )
)

;; Record compliance for a period
(define-public (record-compliance
    (entity-id principal)
    (period uint)
    (total-load uint)
    (clean-supply uint)
  )
  (begin
    (asserts! (not (var-get enforcement-paused)) err-unauthorized)
    (asserts! (is-authorized-auditor tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? slo-targets { entity-id: entity-id })) err-not-found)
    (asserts! (is-none (map-get? compliance-records { entity-id: entity-id, period: period })) err-already-exists)
    
    (let
      (
        (target-info (unwrap! (map-get? slo-targets { entity-id: entity-id }) err-not-found))
        (coverage-pct (if (is-eq total-load u0) u0 (/ (* clean-supply percentage-precision) total-load)))
        (target-pct (get target-percentage target-info))
        (is-compliant (>= coverage-pct target-pct))
        (deficit (if (> total-load clean-supply) (- total-load clean-supply) u0))
      )
      
      ;; Record compliance
      (map-set compliance-records
        { entity-id: entity-id, period: period }
        {
          total-load: total-load,
          clean-supply: clean-supply,
          coverage-percentage: coverage-pct,
          deficit: deficit,
          compliant: is-compliant,
          recorded-at: stacks-block-height
        }
      )
      
      ;; Record violation if not compliant
      (if (not is-compliant)
        (let
          (
            (viol-result (record-violation entity-id period deficit (get penalty-rate target-info)))
          )
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Deposit funds for penalty payment
(define-public (deposit-funds (amount uint))
  (let
    (
      (current-balance (get-deposit-balance tx-sender))
    )
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (ok (map-set entity-deposits
      { entity-id: tx-sender }
      { balance: (+ current-balance amount) }
    ))
  )
)

;; Withdraw unused deposit
(define-public (withdraw-funds (amount uint))
  (let
    (
      (current-balance (get-deposit-balance tx-sender))
    )
    (asserts! (>= current-balance amount) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (ok (map-set entity-deposits
      { entity-id: tx-sender }
      { balance: (- current-balance amount) }
    ))
  )
)

;; Settle penalty from deposit
(define-public (settle-penalty (entity-id principal) (period uint))
  (let
    (
      (violation-info (unwrap! (map-get? violations { entity-id: entity-id, period: period }) err-not-found))
      (penalty-amount (get penalty-amount violation-info))
      (deposit-balance (get-deposit-balance entity-id))
    )
    (asserts! (not (get penalty-paid violation-info)) err-already-settled)
    (asserts! (>= deposit-balance penalty-amount) err-insufficient-funds)
    
    ;; Deduct from deposit
    (map-set entity-deposits
      { entity-id: entity-id }
      { balance: (- deposit-balance penalty-amount) }
    )
    
    ;; Mark as paid
    (map-set violations
      { entity-id: entity-id, period: period }
      (merge violation-info { penalty-paid: true, settled-at: stacks-block-height })
    )
    
    (var-set total-penalties-collected (+ (var-get total-penalties-collected) penalty-amount))
    (ok true)
  )
)

;; Finalize period
(define-public (finalize-period (entity-id principal) (period uint))
  (begin
    (asserts! (is-authorized-auditor tx-sender) err-unauthorized)
    (ok (map-set period-status
      { entity-id: entity-id, period: period }
      { finalized: true, finalized-at: stacks-block-height }
    ))
  )
)

;; Pause enforcement (emergency)
(define-public (pause-enforcement)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set enforcement-paused true))
  )
)

;; Unpause enforcement
(define-public (unpause-enforcement)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set enforcement-paused false))
  )
)

;; read only functions

;; Get SLO target
(define-read-only (get-target (entity-id principal))
  (map-get? slo-targets { entity-id: entity-id })
)

;; Get compliance record
(define-read-only (get-compliance (entity-id principal) (period uint))
  (map-get? compliance-records { entity-id: entity-id, period: period })
)

;; Get violation
(define-read-only (get-violation (entity-id principal) (period uint))
  (map-get? violations { entity-id: entity-id, period: period })
)

;; Get entity deposit balance
(define-read-only (get-entity-deposit (entity-id principal))
  (default-to u0 (get balance (map-get? entity-deposits { entity-id: entity-id })))
)

;; Check if auditor is authorized
(define-read-only (is-auditor-authorized (auditor principal))
  (default-to false (map-get? authorized-auditors auditor))
)

;; Get period status
(define-read-only (get-period-status (entity-id principal) (period uint))
  (map-get? period-status { entity-id: entity-id, period: period })
)

;; Get enforcement statistics
(define-read-only (get-enforcement-stats)
  {
    total-entities: (var-get total-entities),
    total-violations: (var-get total-violations),
    total-penalties-collected: (var-get total-penalties-collected),
    paused: (var-get enforcement-paused)
  }
)

;; Calculate potential penalty
(define-read-only (calculate-penalty (entity-id principal) (deficit uint))
  (let
    (
      (target-info (map-get? slo-targets { entity-id: entity-id }))
    )
    (match target-info
      info (ok (* deficit (get penalty-rate info)))
      err-not-found
    )
  )
)

;; Get owner
(define-read-only (get-owner)
  contract-owner
)

;; private functions

;; Check if sender is authorized auditor
(define-private (is-authorized-auditor (sender principal))
  (default-to false (map-get? authorized-auditors sender))
)

;; Get deposit balance helper
(define-private (get-deposit-balance (entity-id principal))
  (default-to u0 (get balance (map-get? entity-deposits { entity-id: entity-id })))
)

;; Record violation
(define-private (record-violation (entity-id principal) (period uint) (deficit uint) (penalty-rate uint))
  (let
    (
      (penalty-amount (* deficit penalty-rate))
    )
    (map-set violations
      { entity-id: entity-id, period: period }
      {
        deficit-amount: deficit,
        penalty-amount: penalty-amount,
        penalty-paid: false,
        recorded-at: stacks-block-height,
        settled-at: u0
      }
    )
    (var-set total-violations (+ (var-get total-violations) u1))
    (ok true)
  )
)

