;; title: bottle-scanner
;; version: 1.0.0
;; summary: Verify bottle type, weight, condition via reverse vending machines
;; description: Smart contract for scanning and verifying plastic bottles with fraud prevention

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-bottle-type (err u101))
(define-constant err-invalid-weight (err u102))
(define-constant err-invalid-condition (err u103))
(define-constant err-duplicate-scan (err u104))
(define-constant err-machine-not-authorized (err u105))
(define-constant err-bottle-not-found (err u106))
(define-constant err-cooldown-active (err u107))

;; Bottle type constants
(define-constant bottle-type-pet u1)
(define-constant bottle-type-hdpe u2)
(define-constant bottle-type-pp u3)
(define-constant bottle-type-pvc u4)
(define-constant bottle-type-ldpe u5)

;; Condition constants
(define-constant condition-intact u1)
(define-constant condition-crushed u2)
(define-constant condition-damaged u3)

;; Weight limits (in grams)
(define-constant min-bottle-weight u5)
(define-constant max-bottle-weight u2000)

;; Cooldown period (blocks)
(define-constant scan-cooldown u10)

;; Data Variables
(define-data-var total-bottles-scanned uint u0)
(define-data-var total-bottles-verified uint u0)
(define-data-var total-bottles-rejected uint u0)

;; Data Maps

;; Map of verified bottles with their details
(define-map bottles
  { bottle-id: (buff 32) }
  {
    bottle-type: uint,
    weight: uint,
    condition: uint,
    scanner: principal,
    machine-id: (string-ascii 50),
    block-height: uint,
    verified: bool
  }
)

;; Map to track bottle scan history for fraud prevention
(define-map bottle-scan-history
  { bottle-id: (buff 32) }
  {
    scan-count: uint,
    last-scan-block: uint,
    first-scan-block: uint
  }
)

;; Map of authorized vending machines
(define-map authorized-machines
  { machine-id: (string-ascii 50) }
  {
    location: (string-ascii 100),
    active: bool,
    total-scans: uint
  }
)

;; Map to track bottles by machine for statistics
(define-map machine-statistics
  { machine-id: (string-ascii 50) }
  {
    bottles-scanned: uint,
    bottles-verified: uint,
    bottles-rejected: uint
  }
)

;; Map to track user scan history
(define-map user-scan-history
  { user: principal }
  {
    total-scans: uint,
    total-verified: uint,
    last-scan-block: uint
  }
)

;; Private Functions

;; Validate bottle type
(define-private (is-valid-bottle-type (bottle-type uint))
  (or
    (is-eq bottle-type bottle-type-pet)
    (is-eq bottle-type bottle-type-hdpe)
    (is-eq bottle-type bottle-type-pp)
    (is-eq bottle-type bottle-type-pvc)
    (is-eq bottle-type bottle-type-ldpe)
  )
)

;; Validate bottle weight
(define-private (is-valid-weight (weight uint))
  (and
    (>= weight min-bottle-weight)
    (<= weight max-bottle-weight)
  )
)

;; Validate bottle condition
(define-private (is-valid-condition (condition uint))
  (or
    (is-eq condition condition-intact)
    (is-eq condition condition-crushed)
    (is-eq condition condition-damaged)
  )
)

;; Check if bottle is within cooldown period
(define-private (is-within-cooldown (bottle-id (buff 32)))
  (match (map-get? bottle-scan-history { bottle-id: bottle-id })
    history
      (let
        (
          (blocks-since-last-scan (- stacks-block-height (get last-scan-block history)))
        )
        (< blocks-since-last-scan scan-cooldown)
      )
    false
  )
)

;; Update machine statistics
(define-private (update-machine-stats (machine-id (string-ascii 50)) (verified bool))
  (let
    (
      (current-stats (default-to
        { bottles-scanned: u0, bottles-verified: u0, bottles-rejected: u0 }
        (map-get? machine-statistics { machine-id: machine-id })
      ))
    )
    (map-set machine-statistics
      { machine-id: machine-id }
      {
        bottles-scanned: (+ (get bottles-scanned current-stats) u1),
        bottles-verified: (if verified (+ (get bottles-verified current-stats) u1) (get bottles-verified current-stats)),
        bottles-rejected: (if verified (get bottles-rejected current-stats) (+ (get bottles-rejected current-stats) u1))
      }
    )
  )
)

;; Update user scan history
(define-private (update-user-history (user principal) (verified bool))
  (let
    (
      (current-history (default-to
        { total-scans: u0, total-verified: u0, last-scan-block: u0 }
        (map-get? user-scan-history { user: user })
      ))
    )
    (map-set user-scan-history
      { user: user }
      {
        total-scans: (+ (get total-scans current-history) u1),
        total-verified: (if verified (+ (get total-verified current-history) u1) (get total-verified current-history)),
        last-scan-block: stacks-block-height
      }
    )
  )
)

;; Public Functions

;; Authorize a new vending machine
(define-public (authorize-machine (machine-id (string-ascii 50)) (location (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-machines
      { machine-id: machine-id }
      { location: location, active: true, total-scans: u0 }
    ))
  )
)

;; Deactivate a vending machine
(define-public (deactivate-machine (machine-id (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? authorized-machines { machine-id: machine-id })
      machine
        (ok (map-set authorized-machines
          { machine-id: machine-id }
          (merge machine { active: false })
        ))
      err-machine-not-authorized
    )
  )
)

;; Scan and verify a bottle
(define-public (scan-bottle
  (bottle-id (buff 32))
  (bottle-type uint)
  (weight uint)
  (condition uint)
  (machine-id (string-ascii 50))
)
  (let
    (
      (machine (unwrap! (map-get? authorized-machines { machine-id: machine-id }) err-machine-not-authorized))
      (is-valid (and
        (is-valid-bottle-type bottle-type)
        (is-valid-weight weight)
        (is-valid-condition condition)
        (get active machine)
      ))
    )
    (asserts! (not (is-within-cooldown bottle-id)) err-cooldown-active)
    
    ;; Update scan history
    (match (map-get? bottle-scan-history { bottle-id: bottle-id })
      history
        (map-set bottle-scan-history
          { bottle-id: bottle-id }
          {
            scan-count: (+ (get scan-count history) u1),
            last-scan-block: stacks-block-height,
            first-scan-block: (get first-scan-block history)
          }
        )
      (map-set bottle-scan-history
        { bottle-id: bottle-id }
        {
          scan-count: u1,
          last-scan-block: stacks-block-height,
          first-scan-block: stacks-block-height
        }
      )
    )
    
    ;; Store bottle data if valid
    (if is-valid
      (begin
        (map-set bottles
          { bottle-id: bottle-id }
          {
            bottle-type: bottle-type,
            weight: weight,
            condition: condition,
            scanner: tx-sender,
            machine-id: machine-id,
            block-height: stacks-block-height,
            verified: true
          }
        )
        (var-set total-bottles-scanned (+ (var-get total-bottles-scanned) u1))
        (var-set total-bottles-verified (+ (var-get total-bottles-verified) u1))
        (update-machine-stats machine-id true)
        (update-user-history tx-sender true)
        (ok { verified: true, bottle-id: bottle-id })
      )
      (begin
        (var-set total-bottles-scanned (+ (var-get total-bottles-scanned) u1))
        (var-set total-bottles-rejected (+ (var-get total-bottles-rejected) u1))
        (update-machine-stats machine-id false)
        (update-user-history tx-sender false)
        (ok { verified: false, bottle-id: bottle-id })
      )
    )
  )
)

;; Read-only Functions

;; Get bottle details
(define-read-only (get-bottle-info (bottle-id (buff 32)))
  (map-get? bottles { bottle-id: bottle-id })
)

;; Get bottle scan history
(define-read-only (get-bottle-history (bottle-id (buff 32)))
  (map-get? bottle-scan-history { bottle-id: bottle-id })
)

;; Get machine info
(define-read-only (get-machine-info (machine-id (string-ascii 50)))
  (map-get? authorized-machines { machine-id: machine-id })
)

;; Get machine statistics
(define-read-only (get-machine-stats (machine-id (string-ascii 50)))
  (map-get? machine-statistics { machine-id: machine-id })
)

;; Get user scan history
(define-read-only (get-user-history (user principal))
  (map-get? user-scan-history { user: user })
)

;; Get total statistics
(define-read-only (get-total-stats)
  {
    total-scanned: (var-get total-bottles-scanned),
    total-verified: (var-get total-bottles-verified),
    total-rejected: (var-get total-bottles-rejected)
  }
)

