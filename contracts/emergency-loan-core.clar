;; Emergency Loan Wallet Smart Contract
;; A community-backed emergency loan system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-duration (err u104))
(define-constant err-loan-not-active (err u105))
(define-constant err-already-guaranteed (err u106))
(define-constant err-insufficient-guarantees (err u107))
(define-constant err-already-disbursed (err u108))
(define-constant err-not-disbursed (err u109))
(define-constant err-already-repaid (err u110))
(define-constant err-loan-expired (err u111))
(define-constant err-loan-not-expired (err u112))
(define-constant err-insufficient-funds (err u113))
(define-constant err-no-guarantee-found (err u114))
(define-constant err-cannot-withdraw (err u115))
(define-constant err-transfer-failed (err u116))

;; Loan status constants
(define-constant status-pending u1)
(define-constant status-guaranteed u2)
(define-constant status-disbursed u3)
(define-constant status-repaid u4)
(define-constant status-defaulted u5)

;; Configuration constants
(define-constant min-loan-amount u100000) ;; 0.1 STX minimum
(define-constant max-loan-amount u10000000000) ;; 10,000 STX maximum
(define-constant min-duration u144) ;; ~1 day in blocks
(define-constant max-duration u144000) ;; ~1000 days in blocks
(define-constant base-interest-rate u5) ;; 5% base rate
(define-constant interest-period u10000) ;; blocks for base rate calculation

;; Data Variables
(define-data-var loan-nonce uint u0)
(define-data-var total-loans-issued uint u0)
(define-data-var total-loans-repaid uint u0)
(define-data-var total-loans-defaulted uint u0)
(define-data-var total-volume-lent uint u0)
(define-data-var total-volume-repaid uint u0)

;; Data Maps
(define-map loans
  uint
  {
    borrower: principal,
    amount: uint,
    duration: uint,
    interest-rate: uint,
    total-guaranteed: uint,
    status: uint,
    request-height: uint,
    disbursement-height: uint,
    repayment-height: uint,
    total-repayment: uint
  }
)

(define-map guarantees
  { loan-id: uint, guarantor: principal }
  {
    amount: uint,
    withdrawn: bool
  }
)

(define-map loan-guarantors
  uint
  (list 50 principal)
)

(define-map borrower-loans
  principal
  (list 100 uint)
)

(define-map guarantor-history
  principal
  (list 100 uint)
)

(define-map borrower-stats
  principal
  {
    total-borrowed: uint,
    total-repaid: uint,
    active-loans: uint,
    defaulted-loans: uint
  }
)

(define-map guarantor-stats
  principal
  {
    total-guaranteed: uint,
    total-earned: uint,
    active-guarantees: uint,
    defaulted-guarantees: uint
  }
)

;; Private Functions

(define-private (calculate-interest (amount uint) (duration uint))
  (let
    (
      (rate-multiplier (/ (* duration base-interest-rate) interest-period))
      (interest (/ (* amount rate-multiplier) u100))
    )
    interest
  )
)

(define-private (calculate-total-repayment (amount uint) (duration uint))
  (let
    (
      (interest (calculate-interest amount duration))
    )
    (+ amount interest)
  )
)

(define-private (update-borrower-stats (borrower principal) (amount uint) (action (string-ascii 20)))
  (let
    (
      (current-stats (default-to
        { total-borrowed: u0, total-repaid: u0, active-loans: u0, defaulted-loans: u0 }
        (map-get? borrower-stats borrower)
      ))
    )
    (if (is-eq action "borrow")
      (map-set borrower-stats borrower
        (merge current-stats {
          total-borrowed: (+ (get total-borrowed current-stats) amount),
          active-loans: (+ (get active-loans current-stats) u1)
        })
      )
      (if (is-eq action "repay")
        (map-set borrower-stats borrower
          (merge current-stats {
            total-repaid: (+ (get total-repaid current-stats) amount),
            active-loans: (- (get active-loans current-stats) u1)
          })
        )
        (if (is-eq action "default")
          (map-set borrower-stats borrower
            (merge current-stats {
              active-loans: (- (get active-loans current-stats) u1),
              defaulted-loans: (+ (get defaulted-loans current-stats) u1)
            })
          )
          false
        )
      )
    )
    true
  )
)

(define-private (update-guarantor-stats (guarantor principal) (amount uint) (action (string-ascii 20)))
  (let
    (
      (current-stats (default-to
        { total-guaranteed: u0, total-earned: u0, active-guarantees: u0, defaulted-guarantees: u0 }
        (map-get? guarantor-stats guarantor)
      ))
    )
    (if (is-eq action "guarantee")
      (map-set guarantor-stats guarantor
        (merge current-stats {
          total-guaranteed: (+ (get total-guaranteed current-stats) amount),
          active-guarantees: (+ (get active-guarantees current-stats) u1)
        })
      )
      (if (is-eq action "earned")
        (map-set guarantor-stats guarantor
          (merge current-stats {
            total-earned: (+ (get total-earned current-stats) amount),
            active-guarantees: (- (get active-guarantees current-stats) u1)
          })
        )
        (if (is-eq action "default")
          (map-set guarantor-stats guarantor
            (merge current-stats {
              active-guarantees: (- (get active-guarantees current-stats) u1),
              defaulted-guarantees: (+ (get defaulted-guarantees current-stats) u1)
            })
          )
          false
        )
      )
    )
    true
  )
)

(define-private (add-to-list (item uint) (item-list (list 100 uint)))
  (unwrap-panic (as-max-len? (append item-list item) u100))
)

(define-private (add-guarantor-to-list (guarantor principal) (guarantor-list (list 50 principal)))
  (unwrap-panic (as-max-len? (append guarantor-list guarantor) u50))
)

;; Public Functions

(define-public (request-loan (amount uint) (duration uint))
  (let
    (
      (loan-id (+ (var-get loan-nonce) u1))
      (borrower tx-sender)
      (interest (calculate-interest amount duration))
      (current-loans (default-to (list) (map-get? borrower-loans borrower)))
    )
    (asserts! (and (>= amount min-loan-amount) (<= amount max-loan-amount)) err-invalid-amount)
    (asserts! (and (>= duration min-duration) (<= duration max-duration)) err-invalid-duration)
    
    (map-set loans loan-id {
      borrower: borrower,
      amount: amount,
      duration: duration,
      interest-rate: base-interest-rate,
      total-guaranteed: u0,
      status: status-pending,
      request-height: stacks-block-height,
      disbursement-height: u0,
      repayment-height: u0,
      total-repayment: (calculate-total-repayment amount duration)
    })
    
    (map-set borrower-loans borrower (add-to-list loan-id current-loans))
    (map-set loan-guarantors loan-id (list))
    (var-set loan-nonce loan-id)
    (var-set total-loans-issued (+ (var-get total-loans-issued) u1))
    
    (ok loan-id)
  )
)

(define-public (guarantee-loan (loan-id uint) (guarantee-amount uint))
  (let
    (
      (guarantor tx-sender)
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (existing-guarantee (map-get? guarantees { loan-id: loan-id, guarantor: guarantor }))
      (current-guaranteed (get total-guaranteed loan))
      (remaining-needed (- (get amount loan) current-guaranteed))
      (actual-guarantee (if (<= guarantee-amount remaining-needed) guarantee-amount remaining-needed))
      (current-guarantors (default-to (list) (map-get? loan-guarantors loan-id)))
      (guarantor-loans (default-to (list) (map-get? guarantor-history guarantor)))
    )
    (asserts! (is-none existing-guarantee) err-already-guaranteed)
    (asserts! (is-eq (get status loan) status-pending) err-loan-not-active)
    (asserts! (> actual-guarantee u0) err-invalid-amount)
    (asserts! (not (is-eq guarantor (get borrower loan))) err-unauthorized)
    
    (try! (stx-transfer? actual-guarantee guarantor (as-contract tx-sender)))
    
    (map-set guarantees { loan-id: loan-id, guarantor: guarantor }
      { amount: actual-guarantee, withdrawn: false }
    )
    
    (map-set loan-guarantors loan-id (add-guarantor-to-list guarantor current-guarantors))
    (map-set guarantor-history guarantor (add-to-list loan-id guarantor-loans))
    
    (let
      (
        (new-total-guaranteed (+ current-guaranteed actual-guarantee))
      )
      (map-set loans loan-id (merge loan { total-guaranteed: new-total-guaranteed }))
      
      (if (>= new-total-guaranteed (get amount loan))
        (map-set loans loan-id (merge loan { 
          total-guaranteed: new-total-guaranteed,
          status: status-guaranteed 
        }))
        true
      )
    )
    
    (update-guarantor-stats guarantor actual-guarantee "guarantee")
    
    (ok actual-guarantee)
  )
)

(define-public (disburse-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (borrower (get borrower loan))
    )
    (asserts! (is-eq (get status loan) status-guaranteed) err-insufficient-guarantees)
    (asserts! (>= (get total-guaranteed loan) (get amount loan)) err-insufficient-guarantees)
    
    (try! (as-contract (stx-transfer? (get amount loan) tx-sender borrower)))
    
    (map-set loans loan-id (merge loan {
      status: status-disbursed,
      disbursement-height: stacks-block-height
    }))
    
    (update-borrower-stats borrower (get amount loan) "borrow")
    (var-set total-volume-lent (+ (var-get total-volume-lent) (get amount loan)))
    
    (ok true)
  )
)

(define-public (repay-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (borrower (get borrower loan))
      (total-repayment (get total-repayment loan))
      (guarantors (default-to (list) (map-get? loan-guarantors loan-id)))
    )
    (asserts! (is-eq tx-sender borrower) err-unauthorized)
    (asserts! (is-eq (get status loan) status-disbursed) err-not-disbursed)
    (asserts! (<= (+ (get disbursement-height loan) (get duration loan)) stacks-block-height) err-loan-not-expired)
    
    (try! (stx-transfer? total-repayment borrower (as-contract tx-sender)))
    
    (map-set loans loan-id (merge loan {
      status: status-repaid,
      repayment-height: stacks-block-height
    }))
    
    (update-borrower-stats borrower total-repayment "repay")
    (var-set total-loans-repaid (+ (var-get total-loans-repaid) u1))
    (var-set total-volume-repaid (+ (var-get total-volume-repaid) total-repayment))
    
    (ok true)
  )
)

(define-public (withdraw-guarantee (loan-id uint))
  (let
    (
      (guarantor tx-sender)
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (guarantee (unwrap! (map-get? guarantees { loan-id: loan-id, guarantor: guarantor }) err-no-guarantee-found))
      (guarantee-amount (get amount guarantee))
      (total-repayment (get total-repayment loan))
      (total-guaranteed (get total-guaranteed loan))
      (interest-earned (/ (* (- total-repayment (get amount loan)) guarantee-amount) total-guaranteed))
      (total-withdrawal (+ guarantee-amount interest-earned))
    )
    (asserts! (is-eq (get status loan) status-repaid) err-cannot-withdraw)
    (asserts! (not (get withdrawn guarantee)) err-cannot-withdraw)
    
    (try! (as-contract (stx-transfer? total-withdrawal tx-sender guarantor)))
    
    (map-set guarantees { loan-id: loan-id, guarantor: guarantor }
      (merge guarantee { withdrawn: true })
    )
    
    (update-guarantor-stats guarantor interest-earned "earned")
    
    (ok total-withdrawal)
  )
)

(define-public (handle-default (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (borrower (get borrower loan))
      (expiry-height (+ (get disbursement-height loan) (get duration loan)))
    )
    (asserts! (is-eq (get status loan) status-disbursed) err-loan-not-active)
    (asserts! (> stacks-block-height expiry-height) err-loan-not-expired)
    
    (map-set loans loan-id (merge loan { status: status-defaulted }))
    
    (update-borrower-stats borrower u0 "default")
    (var-set total-loans-defaulted (+ (var-get total-loans-defaulted) u1))
    
    (ok true)
  )
)

(define-public (claim-defaulted-collateral (loan-id uint))
  (let
    (
      (guarantor tx-sender)
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (guarantee (unwrap! (map-get? guarantees { loan-id: loan-id, guarantor: guarantor }) err-no-guarantee-found))
    )
    (asserts! (is-eq (get status loan) status-defaulted) err-loan-not-active)
    (asserts! (not (get withdrawn guarantee)) err-cannot-withdraw)
    
    (map-set guarantees { loan-id: loan-id, guarantor: guarantor }
      (merge guarantee { withdrawn: true })
    )
    
    (update-guarantor-stats guarantor u0 "default")
    
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-loan (loan-id uint))
  (ok (map-get? loans loan-id))
)

(define-read-only (get-guarantee (loan-id uint) (guarantor principal))
  (ok (map-get? guarantees { loan-id: loan-id, guarantor: guarantor }))
)

(define-read-only (get-loan-guarantors (loan-id uint))
  (ok (map-get? loan-guarantors loan-id))
)

(define-read-only (get-borrower-loans (borrower principal))
  (ok (map-get? borrower-loans borrower))
)

(define-read-only (get-guarantor-history (guarantor principal))
  (ok (map-get? guarantor-history guarantor))
)

(define-read-only (get-borrower-stats (borrower principal))
  (ok (map-get? borrower-stats borrower))
)

(define-read-only (get-guarantor-stats (guarantor principal))
  (ok (map-get? guarantor-stats guarantor))
)

(define-read-only (get-loan-status (loan-id uint))
  (match (map-get? loans loan-id)
    loan (ok (get status loan))
    err-not-found
  )
)

(define-read-only (get-total-loans-issued)
  (ok (var-get total-loans-issued))
)

(define-read-only (get-total-loans-repaid)
  (ok (var-get total-loans-repaid))
)

(define-read-only (get-total-loans-defaulted)
  (ok (var-get total-loans-defaulted))
)

(define-read-only (get-total-volume-lent)
  (ok (var-get total-volume-lent))
)

(define-read-only (get-total-volume-repaid)
  (ok (var-get total-volume-repaid))
)

(define-read-only (calculate-loan-interest (amount uint) (duration uint))
  (ok (calculate-interest amount duration))
)

(define-read-only (calculate-repayment-amount (amount uint) (duration uint))
  (ok (calculate-total-repayment amount duration))
)

(define-read-only (is-loan-expired (loan-id uint))
  (match (map-get? loans loan-id)
    loan (ok (> stacks-block-height (+ (get disbursement-height loan) (get duration loan))))
    err-not-found
  )
)

(define-read-only (get-loan-nonce)
  (ok (var-get loan-nonce))
)

(define-read-only (get-contract-balance)
  (ok (stx-get-balance (as-contract tx-sender)))
)

;; title: emergency-loan-core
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

