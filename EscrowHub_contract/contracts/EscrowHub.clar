;; title: EscrowHub
;; version: 1.0.0
;; summary: A transaction escrow system requiring buyer, seller, and arbiter signatures
;; description: This contract allows secure escrow transactions where funds are held
;; until the buyer, seller, and arbiter all approve the release, or the arbiter decides
;; to refund the buyer.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-approved (err u105))
(define-constant err-already-completed (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-transfer-failed (err u108))
(define-constant err-invalid-status (err u109))

;; Escrow status constants
(define-constant status-pending u0)
(define-constant status-completed u1)
(define-constant status-refunded u2)
(define-constant status-cancelled u3)

;; data vars
(define-data-var escrow-nonce uint u0)

;; data maps
(define-map escrows
  uint
  {
    buyer: principal,
    seller: principal,
    arbiter: principal,
    amount: uint,
    status: uint,
    buyer-approved: bool,
    seller-approved: bool,
    arbiter-approved: bool,
    created-at: uint
  }
)

;; private functions

(define-private (is-escrow-participant (escrow-id uint) (participant principal))
  (match (map-get? escrows escrow-id)
    escrow (or
      (is-eq participant (get buyer escrow))
      (is-eq participant (get seller escrow))
      (is-eq participant (get arbiter escrow)))
    false
  )
)

;; read only functions

(define-read-only (get-escrow (escrow-id uint))
  (ok (map-get? escrows escrow-id))
)

(define-read-only (get-escrow-nonce)
  (ok (var-get escrow-nonce))
)

(define-read-only (get-escrow-status (escrow-id uint))
  (match (map-get? escrows escrow-id)
    escrow (ok (get status escrow))
    err-not-found
  )
)

(define-read-only (get-approval-status (escrow-id uint))
  (match (map-get? escrows escrow-id)
    escrow (ok {
      buyer-approved: (get buyer-approved escrow),
      seller-approved: (get seller-approved escrow),
      arbiter-approved: (get arbiter-approved escrow)
    })
    err-not-found
  )
)

(define-read-only (is-fully-approved (escrow-id uint))
  (match (map-get? escrows escrow-id)
    escrow (ok (and
      (get buyer-approved escrow)
      (get seller-approved escrow)
      (get arbiter-approved escrow)))
    err-not-found
  )
)

;; public functions

(define-public (create-escrow (seller principal) (arbiter principal) (amount uint))
  (let
    (
      (escrow-id (var-get escrow-nonce))
      (buyer tx-sender)
    )
    ;; Validate inputs
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (not (is-eq buyer seller)) err-unauthorized)
    (asserts! (not (is-eq buyer arbiter)) err-unauthorized)
    (asserts! (not (is-eq seller arbiter)) err-unauthorized)

    ;; Transfer funds from buyer to contract
    (try! (stx-transfer? amount buyer (as-contract tx-sender)))

    ;; Create escrow record
    (map-set escrows escrow-id {
      buyer: buyer,
      seller: seller,
      arbiter: arbiter,
      amount: amount,
      status: status-pending,
      buyer-approved: false,
      seller-approved: false,
      arbiter-approved: false,
      created-at: stacks-block-height
    })

    ;; Increment nonce
    (var-set escrow-nonce (+ escrow-id u1))

    (ok escrow-id)
  )
)

(define-public (approve-escrow (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) err-not-found))
      (caller tx-sender)
      (is-buyer (is-eq caller (get buyer escrow)))
      (is-seller (is-eq caller (get seller escrow)))
      (is-arbiter (is-eq caller (get arbiter escrow)))
    )
    ;; Check escrow is still pending
    (asserts! (is-eq (get status escrow) status-pending) err-already-completed)

    ;; Check caller is a participant
    (asserts! (is-escrow-participant escrow-id caller) err-unauthorized)

    ;; Check if already approved by this party
    (asserts!
      (if is-buyer
        (not (get buyer-approved escrow))
        (if is-seller
          (not (get seller-approved escrow))
          (not (get arbiter-approved escrow))
        )
      )
      err-already-approved
    )

    ;; Update approval based on caller role
    (let
      (
        (updated-escrow (merge escrow
          {
            buyer-approved: (or (get buyer-approved escrow) is-buyer),
            seller-approved: (or (get seller-approved escrow) is-seller),
            arbiter-approved: (or (get arbiter-approved escrow) is-arbiter)
          }
        ))
      )
      ;; Update the escrow
      (map-set escrows escrow-id updated-escrow)

      ;; If all parties approved, release funds
      (if (and
            (get buyer-approved updated-escrow)
            (get seller-approved updated-escrow)
            (get arbiter-approved updated-escrow))
        (release-funds escrow-id)
        (ok true)
      )
    )
  )
)

(define-public (release-funds (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) err-not-found))
    )
    ;; Check escrow is pending
    (asserts! (is-eq (get status escrow) status-pending) err-already-completed)

    ;; Check all parties approved
    (asserts! (get buyer-approved escrow) err-unauthorized)
    (asserts! (get seller-approved escrow) err-unauthorized)
    (asserts! (get arbiter-approved escrow) err-unauthorized)

    ;; Transfer funds to seller
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get seller escrow))))

    ;; Update status to completed
    (map-set escrows escrow-id (merge escrow { status: status-completed }))

    (ok true)
  )
)

(define-public (refund-escrow (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) err-not-found))
      (caller tx-sender)
    )
    ;; Check escrow is pending
    (asserts! (is-eq (get status escrow) status-pending) err-already-completed)

    ;; Only arbiter can initiate refund
    (asserts! (is-eq caller (get arbiter escrow)) err-unauthorized)

    ;; Transfer funds back to buyer
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer escrow))))

    ;; Update status to refunded
    (map-set escrows escrow-id (merge escrow { status: status-refunded }))

    (ok true)
  )
)

(define-public (cancel-escrow (escrow-id uint))
  (let
    (
      (escrow (unwrap! (map-get? escrows escrow-id) err-not-found))
      (caller tx-sender)
    )
    ;; Check escrow is pending
    (asserts! (is-eq (get status escrow) status-pending) err-already-completed)

    ;; Only buyer can cancel if no approvals yet, or arbiter can always cancel
    (asserts!
      (or
        (and
          (is-eq caller (get buyer escrow))
          (not (get buyer-approved escrow))
          (not (get seller-approved escrow))
          (not (get arbiter-approved escrow))
        )
        (is-eq caller (get arbiter escrow))
      )
      err-unauthorized
    )

    ;; Transfer funds back to buyer
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer escrow))))

    ;; Update status to cancelled
    (map-set escrows escrow-id (merge escrow { status: status-cancelled }))

    (ok true)
  )
)
