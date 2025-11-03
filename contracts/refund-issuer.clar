;; title: refund-issuer
;; version: 1.0.0
;; summary: Instant crypto payments, track municipal recycling rates
;; description: Payment processing and recycling analytics for the bottle buyback system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-insufficient-balance (err u201))
(define-constant err-invalid-amount (err u202))
(define-constant err-refund-already-claimed (err u203))
(define-constant err-bottle-not-verified (err u204))
(define-constant err-withdrawal-limit-exceeded (err u205))
(define-constant err-municipality-not-found (err u206))
(define-constant err-invalid-deposit-rate (err u207))

;; Deposit amounts by bottle type (in micro-STX)
(define-constant deposit-pet u100000)      ;; 0.1 STX for PET
(define-constant deposit-hdpe u80000)      ;; 0.08 STX for HDPE
(define-constant deposit-pp u75000)        ;; 0.075 STX for PP
(define-constant deposit-pvc u70000)       ;; 0.07 STX for PVC
(define-constant deposit-ldpe u65000)      ;; 0.065 STX for LDPE

;; Bottle type constants (must match bottle-scanner)
(define-constant bottle-type-pet u1)
(define-constant bottle-type-hdpe u2)
(define-constant bottle-type-pp u3)
(define-constant bottle-type-pvc u4)
(define-constant bottle-type-ldpe u5)

;; Withdrawal limits
(define-constant max-withdrawal-per-transaction u10000000) ;; 10 STX max per withdrawal
(define-constant min-withdrawal-amount u10000)             ;; 0.01 STX minimum

;; Data Variables
(define-data-var total-refunds-issued uint u0)
(define-data-var total-refund-amount uint u0)
(define-data-var total-withdrawals uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps

;; User balance tracking
(define-map user-balances
  { user: principal }
  {
    available-balance: uint,
    total-earned: uint,
    total-withdrawn: uint,
    bottles-redeemed: uint,
    last-activity-block: uint
  }
)

;; Refund claim tracking
(define-map refund-claims
  { bottle-id: (buff 32) }
  {
    claimer: principal,
    amount: uint,
    claimed-at-block: uint,
    bottle-type: uint
  }
)

;; Municipal recycling statistics
(define-map municipality-stats
  { municipality-id: (string-ascii 50) }
  {
    name: (string-ascii 100),
    total-bottles: uint,
    total-refunds: uint,
    bottles-by-type: {
      pet: uint,
      hdpe: uint,
      pp: uint,
      pvc: uint,
      ldpe: uint
    },
    registered-at-block: uint,
    active: bool
  }
)

;; Deposit rate adjustments (optional override rates)
(define-map custom-deposit-rates
  { bottle-type: uint }
  { deposit-amount: uint, updated-at-block: uint }
)

;; Withdrawal history
(define-map withdrawal-history
  { user: principal, withdrawal-id: uint }
  {
    amount: uint,
    withdrawn-at-block: uint,
    tx-sender: principal
  }
)

;; User withdrawal counter
(define-map user-withdrawal-count
  { user: principal }
  { count: uint }
)

;; Private Functions

;; Get deposit amount for bottle type
(define-private (get-deposit-amount (bottle-type uint))
  (match (map-get? custom-deposit-rates { bottle-type: bottle-type })
    rate (get deposit-amount rate)
    (if (is-eq bottle-type bottle-type-pet)
      deposit-pet
      (if (is-eq bottle-type bottle-type-hdpe)
        deposit-hdpe
        (if (is-eq bottle-type bottle-type-pp)
          deposit-pp
          (if (is-eq bottle-type bottle-type-pvc)
            deposit-pvc
            (if (is-eq bottle-type bottle-type-ldpe)
              deposit-ldpe
              u0
            )
          )
        )
      )
    )
  )
)

;; Update municipality statistics
(define-private (update-municipality-stats 
  (municipality-id (string-ascii 50)) 
  (bottle-type uint) 
  (refund-amount uint)
)
  (match (map-get? municipality-stats { municipality-id: municipality-id })
    stats
      (let
        (
          (current-types (get bottles-by-type stats))
          (updated-types 
            (if (is-eq bottle-type bottle-type-pet)
              (merge current-types { pet: (+ (get pet current-types) u1) })
              (if (is-eq bottle-type bottle-type-hdpe)
                (merge current-types { hdpe: (+ (get hdpe current-types) u1) })
                (if (is-eq bottle-type bottle-type-pp)
                  (merge current-types { pp: (+ (get pp current-types) u1) })
                  (if (is-eq bottle-type bottle-type-pvc)
                    (merge current-types { pvc: (+ (get pvc current-types) u1) })
                    (merge current-types { ldpe: (+ (get ldpe current-types) u1) })
                  )
                )
              )
            )
          )
        )
        (map-set municipality-stats
          { municipality-id: municipality-id }
          (merge stats {
            total-bottles: (+ (get total-bottles stats) u1),
            total-refunds: (+ (get total-refunds stats) refund-amount),
            bottles-by-type: updated-types
          })
        )
      )
    true
  )
)

;; Public Functions

;; Register a municipality
(define-public (register-municipality (municipality-id (string-ascii 50)) (name (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set municipality-stats
      { municipality-id: municipality-id }
      {
        name: name,
        total-bottles: u0,
        total-refunds: u0,
        bottles-by-type: { pet: u0, hdpe: u0, pp: u0, pvc: u0, ldpe: u0 },
        registered-at-block: stacks-block-height,
        active: true
      }
    ))
  )
)

;; Set custom deposit rate for bottle type
(define-public (set-deposit-rate (bottle-type uint) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-deposit-rate)
    (ok (map-set custom-deposit-rates
      { bottle-type: bottle-type }
      { deposit-amount: amount, updated-at-block: stacks-block-height }
    ))
  )
)

;; Claim refund for verified bottle
(define-public (claim-refund 
  (bottle-id (buff 32)) 
  (bottle-type uint)
  (municipality-id (string-ascii 50))
)
  (let
    (
      (deposit-amount (get-deposit-amount bottle-type))
      (current-balance (default-to
        { available-balance: u0, total-earned: u0, total-withdrawn: u0, bottles-redeemed: u0, last-activity-block: u0 }
        (map-get? user-balances { user: tx-sender })
      ))
    )
    (asserts! (is-none (map-get? refund-claims { bottle-id: bottle-id })) err-refund-already-claimed)
    (asserts! (> deposit-amount u0) err-invalid-amount)
    
    ;; Record refund claim
    (map-set refund-claims
      { bottle-id: bottle-id }
      {
        claimer: tx-sender,
        amount: deposit-amount,
        claimed-at-block: stacks-block-height,
        bottle-type: bottle-type
      }
    )
    
    ;; Update user balance
    (map-set user-balances
      { user: tx-sender }
      {
        available-balance: (+ (get available-balance current-balance) deposit-amount),
        total-earned: (+ (get total-earned current-balance) deposit-amount),
        total-withdrawn: (get total-withdrawn current-balance),
        bottles-redeemed: (+ (get bottles-redeemed current-balance) u1),
        last-activity-block: stacks-block-height
      }
    )
    
    ;; Update global statistics
    (var-set total-refunds-issued (+ (var-get total-refunds-issued) u1))
    (var-set total-refund-amount (+ (var-get total-refund-amount) deposit-amount))
    
    ;; Update municipality statistics
    (update-municipality-stats municipality-id bottle-type deposit-amount)
    
    (ok { amount: deposit-amount, balance: (+ (get available-balance current-balance) deposit-amount) })
  )
)

;; Withdraw available balance
(define-public (withdraw (amount uint))
  (let
    (
      (user-balance (unwrap! (map-get? user-balances { user: tx-sender }) err-insufficient-balance))
      (withdrawal-count (default-to { count: u0 } (map-get? user-withdrawal-count { user: tx-sender })))
    )
    (asserts! (>= amount min-withdrawal-amount) err-invalid-amount)
    (asserts! (<= amount max-withdrawal-per-transaction) err-withdrawal-limit-exceeded)
    (asserts! (>= (get available-balance user-balance) amount) err-insufficient-balance)
    
    ;; Update user balance
    (map-set user-balances
      { user: tx-sender }
      (merge user-balance {
        available-balance: (- (get available-balance user-balance) amount),
        total-withdrawn: (+ (get total-withdrawn user-balance) amount),
        last-activity-block: stacks-block-height
      })
    )
    
    ;; Record withdrawal
    (map-set withdrawal-history
      { user: tx-sender, withdrawal-id: (get count withdrawal-count) }
      {
        amount: amount,
        withdrawn-at-block: stacks-block-height,
        tx-sender: tx-sender
      }
    )
    
    ;; Update withdrawal count
    (map-set user-withdrawal-count
      { user: tx-sender }
      { count: (+ (get count withdrawal-count) u1) }
    )
    
    ;; Update global statistics
    (var-set total-withdrawals (+ (var-get total-withdrawals) u1))
    
    ;; Transfer STX
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    (ok amount)
  )
)

;; Fund the contract (owner only)
(define-public (fund-contract (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok amount)
  )
)

;; Read-only Functions

;; Get user balance
(define-read-only (get-user-balance (user principal))
  (map-get? user-balances { user: user })
)

;; Get refund claim details
(define-read-only (get-refund-claim (bottle-id (buff 32)))
  (map-get? refund-claims { bottle-id: bottle-id })
)

;; Get municipality statistics
(define-read-only (get-municipality-stats (municipality-id (string-ascii 50)))
  (map-get? municipality-stats { municipality-id: municipality-id })
)

;; Get deposit rate for bottle type
(define-read-only (get-bottle-deposit-rate (bottle-type uint))
  (ok (get-deposit-amount bottle-type))
)

;; Get withdrawal history
(define-read-only (get-withdrawal-info (user principal) (withdrawal-id uint))
  (map-get? withdrawal-history { user: user, withdrawal-id: withdrawal-id })
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-refunds-issued: (var-get total-refunds-issued),
    total-refund-amount: (var-get total-refund-amount),
    total-withdrawals: (var-get total-withdrawals),
    contract-balance: (var-get contract-balance)
  }
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (ok (var-get contract-balance))
)

