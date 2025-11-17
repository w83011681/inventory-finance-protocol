;; Inventory Finance Protocol for SMEs
;; Enables businesses to borrow against tokenized inventory

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-collateral (err u105))
(define-constant err-loan-active (err u106))
(define-constant err-loan-not-active (err u107))
(define-constant err-inventory-pledged (err u108))
(define-constant err-invalid-status (err u109))
(define-constant err-undercollateralized (err u110))
(define-constant err-payment-too-large (err u111))
(define-constant err-inventory-not-pledged (err u112))

;; Configuration constants
(define-constant max-ltv u60) ;; 60% loan-to-value ratio
(define-constant liquidation-threshold u75) ;; 75% collateralization triggers liquidation
(define-constant interest-rate-annual u12) ;; 12% annual interest
(define-constant min-loan-amount u1000)
(define-constant max-loan-duration u52560) ;; ~1 year in blocks
(define-constant blocks-per-year u52560)

;; Data Variables
(define-data-var inventory-nonce uint u0)
(define-data-var loan-nonce uint u0)
(define-data-var total-inventory-value uint u0)
(define-data-var total-loans-outstanding uint u0)
(define-data-var protocol-revenue uint u0)

;; Data Maps
(define-map inventories
  { inventory-id: uint }
  {
    owner: principal,
    item-description: (string-ascii 256),
    quantity: uint,
    unit-value: uint,
    total-value: uint,
    status: (string-ascii 20),
    registered-at: uint,
    updated-at: uint
  }
)

(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    inventory-id: uint,
    principal-amount: uint,
    outstanding-amount: uint,
    interest-rate: uint,
    start-block: uint,
    duration-blocks: uint,
    last-payment-block: uint,
    collateral-value: uint,
    status: (string-ascii 20)
  }
)

(define-map user-inventories
  { owner: principal, index: uint }
  { inventory-id: uint }
)

(define-map user-inventory-count
  { owner: principal }
  { count: uint }
)

(define-map user-loans
  { borrower: principal, index: uint }
  { loan-id: uint }
)

(define-map user-loan-count
  { borrower: principal }
  { count: uint }
)

(define-map inventory-to-loan
  { inventory-id: uint }
  { loan-id: uint }
)

;; Private Functions

(define-private (get-current-block)
  stacks-block-height
)

(define-private (calculate-interest (principal-amount uint) (blocks-elapsed uint) (rate uint))
  (let
    (
      (annual-interest (/ (* principal-amount rate) u100))
      (block-interest (/ annual-interest blocks-per-year))
    )
    (* block-interest blocks-elapsed)
  )
)

(define-private (calculate-total-debt (principal-amount uint) (blocks-elapsed uint) (rate uint))
  (+ principal-amount (calculate-interest principal-amount blocks-elapsed rate))
)

(define-private (get-inventory-count (owner principal))
  (default-to u0 
    (get count (map-get? user-inventory-count { owner: owner }))
  )
)

(define-private (get-loan-count (borrower principal))
  (default-to u0 
    (get count (map-get? user-loan-count { borrower: borrower }))
  )
)

(define-private (increment-inventory-count (owner principal))
  (let
    (
      (current-count (get-inventory-count owner))
    )
    (map-set user-inventory-count
      { owner: owner }
      { count: (+ current-count u1) }
    )
    current-count
  )
)

(define-private (increment-loan-count (borrower principal))
  (let
    (
      (current-count (get-loan-count borrower))
    )
    (map-set user-loan-count
      { borrower: borrower }
      { count: (+ current-count u1) }
    )
    current-count
  )
)

;; Read-Only Functions

(define-read-only (get-inventory (inventory-id uint))
  (map-get? inventories { inventory-id: inventory-id })
)

(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-user-inventory-id (owner principal) (index uint))
  (map-get? user-inventories { owner: owner, index: index })
)

(define-read-only (get-user-loan-id (borrower principal) (index uint))
  (map-get? user-loans { borrower: borrower, index: index })
)

(define-read-only (get-user-inventory-total (owner principal))
  (get-inventory-count owner)
)

(define-read-only (get-user-loan-total (borrower principal))
  (get-loan-count borrower)
)

(define-read-only (get-loan-by-inventory (inventory-id uint))
  (map-get? inventory-to-loan { inventory-id: inventory-id })
)

(define-read-only (calculate-max-loan-amount (inventory-value uint))
  (/ (* inventory-value max-ltv) u100)
)

(define-read-only (calculate-loan-health (loan-id uint))
  (match (map-get? loans { loan-id: loan-id })
    loan-data
    (let
      (
        (blocks-elapsed (- (get-current-block) (get last-payment-block loan-data)))
        (total-debt (calculate-total-debt 
                      (get outstanding-amount loan-data)
                      blocks-elapsed
                      (get interest-rate loan-data)))
        (collateral-value (get collateral-value loan-data))
        (health-ratio (if (> total-debt u0)
                        (/ (* collateral-value u100) total-debt)
                        u0))
      )
      (ok {
        total-debt: total-debt,
        collateral-value: collateral-value,
        health-ratio: health-ratio,
        is-healthy: (>= health-ratio liquidation-threshold)
      })
    )
    err-not-found
  )
)

(define-read-only (get-protocol-stats)
  (ok {
    total-inventory-value: (var-get total-inventory-value),
    total-loans-outstanding: (var-get total-loans-outstanding),
    protocol-revenue: (var-get protocol-revenue),
    inventory-count: (var-get inventory-nonce),
    loan-count: (var-get loan-nonce)
  })
)

;; Public Functions

(define-public (register-inventory 
  (description (string-ascii 256))
  (quantity uint)
  (unit-value uint))
  (let
    (
      (inventory-id (var-get inventory-nonce))
      (total-value (* quantity unit-value))
      (user-index (increment-inventory-count tx-sender))
    )
    (asserts! (> quantity u0) err-invalid-amount)
    (asserts! (> unit-value u0) err-invalid-amount)
    
    (map-set inventories
      { inventory-id: inventory-id }
      {
        owner: tx-sender,
        item-description: description,
        quantity: quantity,
        unit-value: unit-value,
        total-value: total-value,
        status: "active",
        registered-at: (get-current-block),
        updated-at: (get-current-block)
      }
    )
    
    (map-set user-inventories
      { owner: tx-sender, index: user-index }
      { inventory-id: inventory-id }
    )
    
    (var-set inventory-nonce (+ inventory-id u1))
    (var-set total-inventory-value (+ (var-get total-inventory-value) total-value))
    
    (ok inventory-id)
  )
)

(define-public (update-inventory-value
  (inventory-id uint)
  (new-quantity uint)
  (new-unit-value uint))
  (let
    (
      (inventory (unwrap! (map-get? inventories { inventory-id: inventory-id }) err-not-found))
      (old-total-value (get total-value inventory))
      (new-total-value (* new-quantity new-unit-value))
    )
    (asserts! (is-eq tx-sender (get owner inventory)) err-unauthorized)
    (asserts! (is-eq (get status inventory) "active") err-inventory-pledged)
    (asserts! (> new-quantity u0) err-invalid-amount)
    (asserts! (> new-unit-value u0) err-invalid-amount)
    
    (map-set inventories
      { inventory-id: inventory-id }
      (merge inventory {
        quantity: new-quantity,
        unit-value: new-unit-value,
        total-value: new-total-value,
        updated-at: (get-current-block)
      })
    )
    
    (var-set total-inventory-value 
      (+ (- (var-get total-inventory-value) old-total-value) new-total-value))
    
    (ok true)
  )
)

(define-public (request-loan
  (inventory-id uint)
  (requested-amount uint)
  (duration-blocks uint))
  (let
    (
      (inventory (unwrap! (map-get? inventories { inventory-id: inventory-id }) err-not-found))
      (loan-id (var-get loan-nonce))
      (max-loan (calculate-max-loan-amount (get total-value inventory)))
      (user-index (increment-loan-count tx-sender))
    )
    (asserts! (is-eq tx-sender (get owner inventory)) err-unauthorized)
    (asserts! (is-eq (get status inventory) "active") err-inventory-pledged)
    (asserts! (>= requested-amount min-loan-amount) err-invalid-amount)
    (asserts! (<= requested-amount max-loan) err-insufficient-collateral)
    (asserts! (<= duration-blocks max-loan-duration) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    ;; Update inventory status to pledged
    (map-set inventories
      { inventory-id: inventory-id }
      (merge inventory {
        status: "pledged",
        updated-at: (get-current-block)
      })
    )
    
    ;; Create loan
    (map-set loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        inventory-id: inventory-id,
        principal-amount: requested-amount,
        outstanding-amount: requested-amount,
        interest-rate: interest-rate-annual,
        start-block: (get-current-block),
        duration-blocks: duration-blocks,
        last-payment-block: (get-current-block),
        collateral-value: (get total-value inventory),
        status: "active"
      }
    )
    
    ;; Map inventory to loan
    (map-set inventory-to-loan
      { inventory-id: inventory-id }
      { loan-id: loan-id }
    )
    
    ;; Map user to loan
    (map-set user-loans
      { borrower: tx-sender, index: user-index }
      { loan-id: loan-id }
    )
    
    (var-set loan-nonce (+ loan-id u1))
    (var-set total-loans-outstanding (+ (var-get total-loans-outstanding) requested-amount))
    
    (ok loan-id)
  )
)

(define-public (repay-loan
  (loan-id uint)
  (payment-amount uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (blocks-elapsed (- (get-current-block) (get last-payment-block loan)))
      (interest-accrued (calculate-interest 
                          (get outstanding-amount loan)
                          blocks-elapsed
                          (get interest-rate loan)))
      (total-debt (+ (get outstanding-amount loan) interest-accrued))
      (inventory-id (get inventory-id loan))
      (inventory (unwrap! (map-get? inventories { inventory-id: inventory-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get borrower loan)) err-unauthorized)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (> payment-amount u0) err-invalid-amount)
    (asserts! (<= payment-amount total-debt) err-payment-too-large)
    
    (if (>= payment-amount total-debt)
      ;; Full repayment
      (begin
        (map-set loans
          { loan-id: loan-id }
          (merge loan {
            outstanding-amount: u0,
            last-payment-block: (get-current-block),
            status: "repaid"
          })
        )
        
        ;; Release collateral
        (map-set inventories
          { inventory-id: inventory-id }
          (merge inventory {
            status: "active",
            updated-at: (get-current-block)
          })
        )
        
        (var-set total-loans-outstanding 
          (- (var-get total-loans-outstanding) (get outstanding-amount loan)))
        (var-set protocol-revenue (+ (var-get protocol-revenue) interest-accrued))
        
        (ok { repaid: true, remaining-debt: u0 })
      )
      ;; Partial repayment
      (let
        (
          (principal-payment (if (> payment-amount interest-accrued)
                               (- payment-amount interest-accrued)
                               u0))
          (new-outstanding (- (get outstanding-amount loan) principal-payment))
        )
        (map-set loans
          { loan-id: loan-id }
          (merge loan {
            outstanding-amount: new-outstanding,
            last-payment-block: (get-current-block)
          })
        )
        
        (var-set total-loans-outstanding 
          (- (var-get total-loans-outstanding) principal-payment))
        (var-set protocol-revenue (+ (var-get protocol-revenue) (- payment-amount principal-payment)))
        
        (ok { repaid: false, remaining-debt: new-outstanding })
      )
    )
  )
)

(define-public (liquidate-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (health-check (unwrap! (calculate-loan-health loan-id) err-not-found))
      (inventory-id (get inventory-id loan))
      (inventory (unwrap! (map-get? inventories { inventory-id: inventory-id }) err-not-found))
    )
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (not (get is-healthy health-check)) err-invalid-status)
    
    ;; Mark loan as liquidated
    (map-set loans
      { loan-id: loan-id }
      (merge loan {
        outstanding-amount: u0,
        status: "liquidated"
      })
    )
    
    ;; Mark inventory as liquidated
    (map-set inventories
      { inventory-id: inventory-id }
      (merge inventory {
        status: "liquidated",
        updated-at: (get-current-block)
      })
    )
    
    (var-set total-loans-outstanding 
      (- (var-get total-loans-outstanding) (get outstanding-amount loan)))
    
    (ok true)
  )
)

(define-public (update-collateral-value
  (loan-id uint)
  (new-collateral-value uint))
  (let
    (
      (loan (unwrap! (map-get? loans { loan-id: loan-id }) err-not-found))
      (inventory-id (get inventory-id loan))
      (inventory (unwrap! (map-get? inventories { inventory-id: inventory-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (> new-collateral-value u0) err-invalid-amount)
    
    (map-set loans
      { loan-id: loan-id }
      (merge loan {
        collateral-value: new-collateral-value
      })
    )
    
    (ok true)
  )
)

;; title: inventory-finance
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

