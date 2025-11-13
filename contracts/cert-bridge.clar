;; title: cert-bridge
;; version: 1.0.0
;; summary: Granular certificates (EACs) import, retire, and proof
;; description: Bridge contract for managing Energy Attribute Certificates with
;;              import, retirement, and cryptographic proof capabilities

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-insufficient-balance (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-amount (err u205))
(define-constant err-already-retired (err u206))
(define-constant err-invalid-attributes (err u207))
(define-constant err-bridge-paused (err u208))

;; Minimum certificate amount (1 MWh in kWh)
(define-constant min-cert-amount u1000)

;; Maximum certificate amount (1 million MWh in kWh)
(define-constant max-cert-amount u1000000000)

;; data vars
(define-data-var total-certificates uint u0)
(define-data-var total-retired uint u0)
(define-data-var bridge-paused bool false)
(define-data-var retirement-nonce uint u0)

;; data maps

;; Certificate registry: stores imported certificates
(define-map certificates
  { certificate-id: (string-ascii 64) }
  {
    owner: principal,
    amount: uint,
    source-type: (string-ascii 30),
    location: (string-ascii 50),
    generation-period: uint,
    imported-at: uint,
    imported-by: principal,
    registry-source: (string-ascii 50),
    active: bool
  }
)

;; Certificate balances: tracks ownership
(define-map cert-balances
  { owner: principal, certificate-id: (string-ascii 64) }
  { balance: uint }
)

;; Retirement records: immutable proof of certificate retirement
(define-map retirements
  { retirement-id: uint }
  {
    certificate-id: (string-ascii 64),
    amount: uint,
    retired-by: principal,
    retired-at: uint,
    beneficiary: principal,
    purpose: (string-ascii 100),
    proof-hash: (buff 20)
  }
)

;; Certificate attributes: additional metadata
(define-map cert-attributes
  { certificate-id: (string-ascii 64), key: (string-ascii 30) }
  { value: (string-ascii 100) }
)

;; Authorized importers
(define-map authorized-importers principal bool)

;; Registry whitelist
(define-map whitelisted-registries (string-ascii 50) bool)

;; public functions

;; Initialize contract
(define-public (initialize)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-importers contract-owner true)
    (ok true)
  )
)

;; Add authorized importer
(define-public (add-importer (importer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-importers importer true))
  )
)

;; Remove authorized importer
(define-public (remove-importer (importer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-importers importer false))
  )
)

;; Whitelist a registry
(define-public (whitelist-registry (registry (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set whitelisted-registries registry true))
  )
)

;; Import certificate from external registry
(define-public (import-certificate
    (certificate-id (string-ascii 64))
    (owner principal)
    (amount uint)
    (source-type (string-ascii 30))
    (location (string-ascii 50))
    (generation-period uint)
    (registry-source (string-ascii 50))
  )
  (begin
    (asserts! (not (var-get bridge-paused)) err-bridge-paused)
    (asserts! (is-authorized-importer tx-sender) err-unauthorized)
    (asserts! (and (>= amount min-cert-amount) (<= amount max-cert-amount)) err-invalid-amount)
    (asserts! (is-registry-whitelisted registry-source) err-unauthorized)
    (asserts! (is-none (map-get? certificates { certificate-id: certificate-id })) err-already-exists)
    
    ;; Create certificate record
    (map-set certificates
      { certificate-id: certificate-id }
      {
        owner: owner,
        amount: amount,
        source-type: source-type,
        location: location,
        generation-period: generation-period,
        imported-at: stacks-block-height,
        imported-by: tx-sender,
        registry-source: registry-source,
        active: true
      }
    )
    
    ;; Set initial balance
    (map-set cert-balances
      { owner: owner, certificate-id: certificate-id }
      { balance: amount }
    )
    
    (var-set total-certificates (+ (var-get total-certificates) u1))
    (ok certificate-id)
  )
)

;; Transfer certificate ownership
(define-public (transfer-certificate
    (certificate-id (string-ascii 64))
    (amount uint)
    (recipient principal)
  )
  (let
    (
      (sender-balance (get-balance tx-sender certificate-id))
      (recipient-balance (get-balance recipient certificate-id))
    )
    (asserts! (not (var-get bridge-paused)) err-bridge-paused)
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Update balances
    (map-set cert-balances
      { owner: tx-sender, certificate-id: certificate-id }
      { balance: (- sender-balance amount) }
    )
    
    (map-set cert-balances
      { owner: recipient, certificate-id: certificate-id }
      { balance: (+ recipient-balance amount) }
    )
    
    (ok true)
  )
)

;; Retire certificate with proof
(define-public (retire-certificate
    (certificate-id (string-ascii 64))
    (amount uint)
    (beneficiary principal)
    (purpose (string-ascii 100))
  )
  (let
    (
      (balance (get-balance tx-sender certificate-id))
      (retirement-id (var-get retirement-nonce))
      (proof-hash (hash160 (concat (unwrap-panic (to-consensus-buff? certificate-id)) (unwrap-panic (to-consensus-buff? purpose)))))
    )
    (asserts! (not (var-get bridge-paused)) err-bridge-paused)
    (asserts! (>= balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Reduce balance
    (map-set cert-balances
      { owner: tx-sender, certificate-id: certificate-id }
      { balance: (- balance amount) }
    )
    
    ;; Create retirement record
    (map-set retirements
      { retirement-id: retirement-id }
      {
        certificate-id: certificate-id,
        amount: amount,
        retired-by: tx-sender,
        retired-at: stacks-block-height,
        beneficiary: beneficiary,
        purpose: purpose,
        proof-hash: proof-hash
      }
    )
    
    (var-set retirement-nonce (+ retirement-id u1))
    (var-set total-retired (+ (var-get total-retired) amount))
    (ok retirement-id)
  )
)

;; Set certificate attribute
(define-public (set-attribute
    (certificate-id (string-ascii 64))
    (key (string-ascii 30))
    (value (string-ascii 100))
  )
  (let
    (
      (cert (unwrap! (map-get? certificates { certificate-id: certificate-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner cert)) err-unauthorized)
    (ok (map-set cert-attributes
      { certificate-id: certificate-id, key: key }
      { value: value }
    ))
  )
)

;; Pause bridge (emergency)
(define-public (pause-bridge)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set bridge-paused true))
  )
)

;; Unpause bridge
(define-public (unpause-bridge)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set bridge-paused false))
  )
)

;; read only functions

;; Get certificate info
(define-read-only (get-certificate (certificate-id (string-ascii 64)))
  (map-get? certificates { certificate-id: certificate-id })
)

;; Get certificate balance
(define-read-only (get-certificate-balance (owner principal) (certificate-id (string-ascii 64)))
  (default-to u0 (get balance (map-get? cert-balances { owner: owner, certificate-id: certificate-id })))
)

;; Get retirement record
(define-read-only (get-retirement (retirement-id uint))
  (map-get? retirements { retirement-id: retirement-id })
)

;; Get certificate attribute
(define-read-only (get-attribute (certificate-id (string-ascii 64)) (key (string-ascii 30)))
  (map-get? cert-attributes { certificate-id: certificate-id, key: key })
)

;; Check if importer is authorized
(define-read-only (is-importer-authorized (importer principal))
  (default-to false (map-get? authorized-importers importer))
)

;; Check if registry is whitelisted
(define-read-only (is-registry-whitelisted-check (registry (string-ascii 50)))
  (default-to false (map-get? whitelisted-registries registry))
)

;; Get bridge statistics
(define-read-only (get-bridge-stats)
  {
    total-certificates: (var-get total-certificates),
    total-retired: (var-get total-retired),
    retirement-nonce: (var-get retirement-nonce),
    paused: (var-get bridge-paused)
  }
)

;; Get owner
(define-read-only (get-owner)
  contract-owner
)

;; private functions

;; Check if sender is authorized importer
(define-private (is-authorized-importer (sender principal))
  (default-to false (map-get? authorized-importers sender))
)

;; Check if registry is whitelisted
(define-private (is-registry-whitelisted (registry (string-ascii 50)))
  (default-to false (map-get? whitelisted-registries registry))
)

;; Get balance helper
(define-private (get-balance (owner principal) (certificate-id (string-ascii 64)))
  (default-to u0 (get balance (map-get? cert-balances { owner: owner, certificate-id: certificate-id })))
)

