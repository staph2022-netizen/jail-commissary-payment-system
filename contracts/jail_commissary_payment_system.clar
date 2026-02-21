;; title: jail_commissary_payment_system
;; version: 1.0.0
;; summary: Smart contract for Jail Commissary Payment System

(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INSUFFICIENT-BALANCE u402)
(define-constant ERR-INMATE-NOT-FOUND u404)
(define-constant ERR-INVALID-AMOUNT u405)
(define-constant ERR-ACCOUNT-LOCKED u406)

(define-map inmate-accounts
  { inmate-id: (string-ascii 20) }
  {
    balance: uint,
    account-holder: principal,
    created-at: uint,
    is-active: bool,
    total-spent: uint
  }
)

(define-map commissary-transactions
  { tx-id: uint }
  {
    inmate-id: (string-ascii 20),
    amount: uint,
    transaction-type: (string-ascii 10),
    timestamp: uint,
    description: (string-ascii 100)
  }
)

(define-data-var transaction-counter uint u0)
(define-data-var contract-owner principal tx-sender)

(define-public (create-inmate-account (inmate-id (string-ascii 20)) (initial-balance uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (> initial-balance u0) (err ERR-INVALID-AMOUNT))
    (map-set inmate-accounts
      { inmate-id: inmate-id }
      {
        balance: initial-balance,
        account-holder: tx-sender,
        created-at: burn-block-height,
        is-active: true,
        total-spent: u0
      }
    )
    (ok true)
  )
)

(define-public (deposit-funds (inmate-id (string-ascii 20)) (amount uint))
  (let ((account (map-get? inmate-accounts { inmate-id: inmate-id })))
    (begin
      (asserts! (is-some account) (err ERR-INMATE-NOT-FOUND))
      (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
      (let ((current-account (unwrap! account (err ERR-INMATE-NOT-FOUND))))
        (begin
          (asserts! (get is-active current-account) (err ERR-ACCOUNT-LOCKED))
          (map-set inmate-accounts
            { inmate-id: inmate-id }
            (merge current-account { balance: (+ (get balance current-account) amount) })
          )
          (var-set transaction-counter (+ (var-get transaction-counter) u1))
          (map-set commissary-transactions
            { tx-id: (var-get transaction-counter) }
            {
              inmate-id: inmate-id,
              amount: amount,
              transaction-type: "DEPOSIT",
              timestamp: burn-block-height,
              description: "Fund deposit"
            }
          )
          (ok true)
        )
      )
    )
  )
)

(define-public (purchase-commissary (inmate-id (string-ascii 20)) (amount uint) (item (string-ascii 100)))
  (let ((account (map-get? inmate-accounts { inmate-id: inmate-id })))
    (begin
      (asserts! (is-some account) (err ERR-INMATE-NOT-FOUND))
      (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
      (let ((current-account (unwrap! account (err ERR-INMATE-NOT-FOUND))))
        (begin
          (asserts! (>= (get balance current-account) amount) (err ERR-INSUFFICIENT-BALANCE))
          (asserts! (get is-active current-account) (err ERR-ACCOUNT-LOCKED))
          (map-set inmate-accounts
            { inmate-id: inmate-id }
            (merge current-account
              {
                balance: (- (get balance current-account) amount),
                total-spent: (+ (get total-spent current-account) amount)
              }
            )
          )
          (var-set transaction-counter (+ (var-get transaction-counter) u1))
          (map-set commissary-transactions
            { tx-id: (var-get transaction-counter) }
            {
              inmate-id: inmate-id,
              amount: amount,
              transaction-type: "PURCHASE",
              timestamp: burn-block-height,
              description: item
            }
          )
          (ok true)
        )
      )
    )
  )
)

(define-public (deactivate-account (inmate-id (string-ascii 20)))
  (let ((account (map-get? inmate-accounts { inmate-id: inmate-id })))
    (begin
      (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
      (asserts! (is-some account) (err ERR-INMATE-NOT-FOUND))
      (let ((current-account (unwrap! account (err ERR-INMATE-NOT-FOUND))))
        (begin
          (map-set inmate-accounts
            { inmate-id: inmate-id }
            (merge current-account { is-active: false })
          )
          (ok true)
        )
      )
    )
  )
)

(define-read-only (get-inmate-balance (inmate-id (string-ascii 20)))
  (let ((account (map-get? inmate-accounts { inmate-id: inmate-id })))
    (match account
      account-data (ok (get balance account-data))
      (err ERR-INMATE-NOT-FOUND)
    )
  )
)

(define-read-only (get-inmate-account (inmate-id (string-ascii 20)))
  (map-get? inmate-accounts { inmate-id: inmate-id })
)

(define-read-only (get-transaction (tx-id uint))
  (map-get? commissary-transactions { tx-id: tx-id })
)
