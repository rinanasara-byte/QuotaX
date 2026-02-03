;; QuotaX - Import Quota Enforcement Smart Contract
;; Manages trade import quotas with blockchain transparency

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-quota-exceeded (err u104))
(define-constant err-quota-inactive (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-allocation-not-found (err u107))
(define-constant err-insufficient-allocation (err u108))
(define-constant err-invalid-period (err u109))
(define-constant err-quota-disabled (err u110))

;; Data Variables
(define-data-var quota-counter uint u0)
(define-data-var allocation-counter uint u0)
(define-data-var import-record-counter uint u0)

;; Data Maps

;; Quota Definition: Product quotas with limits and periods
(define-map quotas
  { quota-id: uint }
  {
    product-name: (string-ascii 100),
    max-quantity: uint,
    current-used: uint,
    period-start: uint,
    period-end: uint,
    enabled: bool,
    creator: principal
  }
)

;; Importer Allocations: Individual importer quota allocations
(define-map allocations
  { allocation-id: uint }
  {
    quota-id: uint,
    importer: principal,
    allocated-quantity: uint,
    used-quantity: uint,
    status: (string-ascii 20),
    granted-at: uint
  }
)

;; Import Records: Track individual import transactions
(define-map import-records
  { record-id: uint }
  {
    allocation-id: uint,
    importer: principal,
    quantity: uint,
    timestamp: uint,
    reference: (string-ascii 50)
  }
)

;; Importer to Allocation Lookup
(define-map importer-allocations
  { importer: principal, quota-id: uint }
  { allocation-id: uint }
)

;; Admin List
(define-map administrators
  { admin: principal }
  { active: bool }
)

;; Initialize contract owner as admin
(map-set administrators { admin: contract-owner } { active: true })

;; Read-only functions

(define-read-only (get-quota (quota-id uint))
  (map-get? quotas { quota-id: quota-id })
)

(define-read-only (get-allocation (allocation-id uint))
  (map-get? allocations { allocation-id: allocation-id })
)

(define-read-only (get-import-record (record-id uint))
  (map-get? import-records { record-id: record-id })
)

(define-read-only (get-importer-allocation (importer principal) (quota-id uint))
  (match (map-get? importer-allocations { importer: importer, quota-id: quota-id })
    lookup (map-get? allocations { allocation-id: (get allocation-id lookup) })
    none
  )
)

(define-read-only (get-quota-remaining (quota-id uint))
  (match (map-get? quotas { quota-id: quota-id })
    quota (ok (- (get max-quantity quota) (get current-used quota)))
    err-not-found
  )
)

(define-read-only (get-allocation-remaining (allocation-id uint))
  (match (map-get? allocations { allocation-id: allocation-id })
    allocation (ok (- (get allocated-quantity allocation) (get used-quantity allocation)))
    err-allocation-not-found
  )
)

(define-read-only (is-admin (user principal))
  (default-to false (get active (map-get? administrators { admin: user })))
)

(define-read-only (get-quota-counter)
  (ok (var-get quota-counter))
)

(define-read-only (get-allocation-counter)
  (ok (var-get allocation-counter))
)

(define-read-only (get-import-record-counter)
  (ok (var-get import-record-counter))
)

(define-read-only (check-quota-active (quota-id uint) (current-block uint))
  (match (map-get? quotas { quota-id: quota-id })
    quota (ok (and 
                (get enabled quota)
                (>= current-block (get period-start quota))
                (<= current-block (get period-end quota))))
    err-not-found
  )
)

;; Public functions

;; Admin: Add new administrator
(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrators { admin: new-admin } { active: true }))
  )
)

;; Admin: Remove administrator
(define-public (remove-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrators { admin: admin } { active: false }))
  )
)

;; Admin: Create new quota
(define-public (create-quota 
  (product-name (string-ascii 100))
  (max-quantity uint)
  (period-start uint)
  (period-end uint))
  (let
    (
      (new-quota-id (+ (var-get quota-counter) u1))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    (asserts! (> max-quantity u0) err-invalid-amount)
    (asserts! (< period-start period-end) err-invalid-period)
    
    (map-set quotas
      { quota-id: new-quota-id }
      {
        product-name: product-name,
        max-quantity: max-quantity,
        current-used: u0,
        period-start: period-start,
        period-end: period-end,
        enabled: true,
        creator: tx-sender
      }
    )
    (var-set quota-counter new-quota-id)
    (ok new-quota-id)
  )
)

;; Admin: Update quota parameters
(define-public (update-quota-limit (quota-id uint) (new-max-quantity uint))
  (let
    (
      (quota (unwrap! (map-get? quotas { quota-id: quota-id }) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    (asserts! (> new-max-quantity u0) err-invalid-amount)
    (asserts! (>= new-max-quantity (get current-used quota)) err-invalid-amount)
    
    (ok (map-set quotas
      { quota-id: quota-id }
      (merge quota { max-quantity: new-max-quantity })
    ))
  )
)

;; Admin: Enable/Disable quota
(define-public (set-quota-status (quota-id uint) (enabled bool))
  (let
    (
      (quota (unwrap! (map-get? quotas { quota-id: quota-id }) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    
    (ok (map-set quotas
      { quota-id: quota-id }
      (merge quota { enabled: enabled })
    ))
  )
)

;; Admin: Grant allocation to importer
(define-public (grant-allocation
  (quota-id uint)
  (importer principal)
  (allocated-quantity uint))
  (let
    (
      (quota (unwrap! (map-get? quotas { quota-id: quota-id }) err-not-found))
      (new-allocation-id (+ (var-get allocation-counter) u1))
      (existing-lookup (map-get? importer-allocations { importer: importer, quota-id: quota-id }))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    (asserts! (get enabled quota) err-quota-disabled)
    (asserts! (> allocated-quantity u0) err-invalid-amount)
    (asserts! (is-none existing-lookup) err-already-exists)
    
    ;; Check if allocation would exceed remaining quota
    (asserts! (<= (+ (get current-used quota) allocated-quantity) (get max-quantity quota)) err-quota-exceeded)
    
    (map-set allocations
      { allocation-id: new-allocation-id }
      {
        quota-id: quota-id,
        importer: importer,
        allocated-quantity: allocated-quantity,
        used-quantity: u0,
        status: "active",
        granted-at: stacks-block-height
      }
    )
    
    (map-set importer-allocations
      { importer: importer, quota-id: quota-id }
      { allocation-id: new-allocation-id }
    )
    
    (var-set allocation-counter new-allocation-id)
    (ok new-allocation-id)
  )
)

;; Importer: Register import against allocation
(define-public (register-import
  (allocation-id uint)
  (quantity uint)
  (reference (string-ascii 50)))
  (let
    (
      (allocation (unwrap! (map-get? allocations { allocation-id: allocation-id }) err-allocation-not-found))
      (quota (unwrap! (map-get? quotas { quota-id: (get quota-id allocation) }) err-not-found))
      (new-record-id (+ (var-get import-record-counter) u1))
      (new-used-quantity (+ (get used-quantity allocation) quantity))
      (new-quota-used (+ (get current-used quota) quantity))
    )
    ;; Verify importer
    (asserts! (is-eq tx-sender (get importer allocation)) err-unauthorized)
    
    ;; Check quota is active
    (asserts! (get enabled quota) err-quota-disabled)
    (asserts! (>= stacks-block-height (get period-start quota)) err-quota-inactive)
    (asserts! (<= stacks-block-height (get period-end quota)) err-quota-inactive)
    
    ;; Validate quantity
    (asserts! (> quantity u0) err-invalid-amount)
    (asserts! (<= new-used-quantity (get allocated-quantity allocation)) err-insufficient-allocation)
    (asserts! (<= new-quota-used (get max-quantity quota)) err-quota-exceeded)
    
    ;; Create import record
    (map-set import-records
      { record-id: new-record-id }
      {
        allocation-id: allocation-id,
        importer: tx-sender,
        quantity: quantity,
        timestamp: stacks-block-height,
        reference: reference
      }
    )
    
    ;; Update allocation usage
    (map-set allocations
      { allocation-id: allocation-id }
      (merge allocation { used-quantity: new-used-quantity })
    )
    
    ;; Update quota usage
    (map-set quotas
      { quota-id: (get quota-id allocation) }
      (merge quota { current-used: new-quota-used })
    )
    
    (var-set import-record-counter new-record-id)
    (ok new-record-id)
  )
)

;; Admin: Increase allocation for importer
(define-public (increase-allocation
  (allocation-id uint)
  (additional-quantity uint))
  (let
    (
      (allocation (unwrap! (map-get? allocations { allocation-id: allocation-id }) err-allocation-not-found))
      (quota (unwrap! (map-get? quotas { quota-id: (get quota-id allocation) }) err-not-found))
      (new-allocated (+ (get allocated-quantity allocation) additional-quantity))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    (asserts! (> additional-quantity u0) err-invalid-amount)
    
    ;; Verify won't exceed quota
    (asserts! (<= (+ (get current-used quota) additional-quantity) (get max-quantity quota)) err-quota-exceeded)
    
    (ok (map-set allocations
      { allocation-id: allocation-id }
      (merge allocation { allocated-quantity: new-allocated })
    ))
  )
)

;; Admin: Revoke allocation
(define-public (revoke-allocation (allocation-id uint))
  (let
    (
      (allocation (unwrap! (map-get? allocations { allocation-id: allocation-id }) err-allocation-not-found))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    
    (ok (map-set allocations
      { allocation-id: allocation-id }
      (merge allocation { status: "revoked" })
    ))
  )
)

;; Admin: Reset quota usage (for new period)
(define-public (reset-quota-usage
  (quota-id uint)
  (new-period-start uint)
  (new-period-end uint))
  (let
    (
      (quota (unwrap! (map-get? quotas { quota-id: quota-id }) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-unauthorized)
    (asserts! (< new-period-start new-period-end) err-invalid-period)
    
    (ok (map-set quotas
      { quota-id: quota-id }
      (merge quota {
        current-used: u0,
        period-start: new-period-start,
        period-end: new-period-end
      })
    ))
  )
)

;; title: quota-enforcement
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

