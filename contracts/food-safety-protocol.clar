;; food-safety-protocol.clar
;; Track expiration dates, temperature violations, and coordinate health compliance inspections

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-reported (err u203))
(define-constant err-invalid-date (err u204))
(define-constant err-expired (err u205))
(define-constant err-invalid-status (err u206))

;; Data Variables
(define-data-var inspection-counter uint u0)
(define-data-var violation-counter uint u0)
(define-data-var food-item-counter uint u0)
(define-data-var min-safe-temp int 1)
(define-data-var max-safe-temp int 7)

;; Data Maps
(define-map food-items
  uint
  {
    fridge-id: uint,
    name: (string-ascii 100),
    added-by: principal,
    added-at: uint,
    expiration-date: uint,
    quantity: uint,
    is-expired: bool,
    is-removed: bool,
    removed-at: uint
  }
)

(define-map temperature-violations
  uint
  {
    fridge-id: uint,
    temperature: int,
    reported-by: principal,
    reported-at: uint,
    duration-blocks: uint,
    is-resolved: bool,
    resolved-at: uint,
    severity: (string-ascii 20)
  }
)

(define-map health-inspections
  uint
  {
    fridge-id: uint,
    inspector: principal,
    inspection-date: uint,
    status: (string-ascii 20),
    violations-found: uint,
    notes: (string-ascii 500),
    next-inspection: uint,
    passed: bool
  }
)

(define-map fridge-compliance-score
  uint
  { score: uint, last-updated: uint, total-violations: uint }
)

(define-map authorized-inspectors
  principal
  { authorized: bool, authorized-at: uint }
)

(define-map fridge-food-items
  uint
  { item-ids: (list 100 uint), count: uint }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-inspector)
  (default-to false (get authorized (map-get? authorized-inspectors tx-sender)))
)

(define-private (calculate-severity (temperature int))
  (if (or (< temperature (- (var-get min-safe-temp) 5)) (> temperature (+ (var-get max-safe-temp) 5)))
    "critical"
    (if (or (< temperature (var-get min-safe-temp)) (> temperature (var-get max-safe-temp)))
      "high"
      "medium"
    )
  )
)

;; Read-Only Functions
(define-read-only (get-food-item (item-id uint))
  (map-get? food-items item-id)
)

(define-read-only (get-violation (violation-id uint))
  (map-get? temperature-violations violation-id)
)

(define-read-only (get-inspection (inspection-id uint))
  (map-get? health-inspections inspection-id)
)

(define-read-only (get-compliance-score (fridge-id uint))
  (default-to { score: u100, last-updated: u0, total-violations: u0 } (map-get? fridge-compliance-score fridge-id))
)

(define-read-only (is-inspector (inspector principal))
  (default-to false (get authorized (map-get? authorized-inspectors inspector)))
)

(define-read-only (get-fridge-items (fridge-id uint))
  (default-to { item-ids: (list), count: u0 } (map-get? fridge-food-items fridge-id))
)

(define-read-only (is-item-expired (item-id uint))
  (match (map-get? food-items item-id)
    item (ok (>= stacks-block-height (get expiration-date item)))
    (err err-not-found)
  )
)

(define-read-only (get-safe-temperature-range)
  (ok { min: (var-get min-safe-temp), max: (var-get max-safe-temp) })
)

(define-read-only (get-total-violations)
  (var-get violation-counter)
)

(define-read-only (get-total-inspections)
  (var-get inspection-counter)
)

;; Public Functions
(define-public (add-food-item (fridge-id uint) (name (string-ascii 100)) (expiration-date uint) (quantity uint))
  (let (
    (new-id (+ (var-get food-item-counter) u1))
    (fridge-items (default-to { item-ids: (list), count: u0 } (map-get? fridge-food-items fridge-id)))
  )
    (asserts! (> expiration-date stacks-block-height) err-invalid-date)
    (asserts! (> quantity u0) err-invalid-date)
    
    (map-set food-items new-id {
      fridge-id: fridge-id,
      name: name,
      added-by: tx-sender,
      added-at: stacks-block-height,
      expiration-date: expiration-date,
      quantity: quantity,
      is-expired: false,
      is-removed: false,
      removed-at: u0
    })
    
    (map-set fridge-food-items fridge-id {
      item-ids: (unwrap-panic (as-max-len? (append (get item-ids fridge-items) new-id) u100)),
      count: (+ (get count fridge-items) u1)
    })
    
    (var-set food-item-counter new-id)
    (ok new-id)
  )
)

(define-public (mark-item-expired (item-id uint))
  (let (
    (item (unwrap! (map-get? food-items item-id) err-not-found))
  )
    (asserts! (>= stacks-block-height (get expiration-date item)) err-invalid-date)
    
    (map-set food-items item-id (merge item {
      is-expired: true
    }))
    (ok true)
  )
)

(define-public (remove-food-item (item-id uint))
  (let (
    (item (unwrap! (map-get? food-items item-id) err-not-found))
  )
    (map-set food-items item-id (merge item {
      is-removed: true,
      removed-at: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (report-temperature-violation (fridge-id uint) (temperature int) (duration-blocks uint))
  (let (
    (new-id (+ (var-get violation-counter) u1))
    (severity (calculate-severity temperature))
    (compliance (get-compliance-score fridge-id))
  )
    (map-set temperature-violations new-id {
      fridge-id: fridge-id,
      temperature: temperature,
      reported-by: tx-sender,
      reported-at: stacks-block-height,
      duration-blocks: duration-blocks,
      is-resolved: false,
      resolved-at: u0,
      severity: severity
    })
    
    (map-set fridge-compliance-score fridge-id {
      score: (if (>= (get score compliance) u10) (- (get score compliance) u10) u0),
      last-updated: stacks-block-height,
      total-violations: (+ (get total-violations compliance) u1)
    })
    
    (var-set violation-counter new-id)
    (ok new-id)
  )
)

(define-public (resolve-violation (violation-id uint))
  (let (
    (violation (unwrap! (map-get? temperature-violations violation-id) err-not-found))
  )
    (asserts! (is-authorized-inspector) err-unauthorized)
    
    (map-set temperature-violations violation-id (merge violation {
      is-resolved: true,
      resolved-at: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (conduct-inspection (fridge-id uint) (status (string-ascii 20)) (violations-found uint) (notes (string-ascii 500)) (passed bool))
  (let (
    (new-id (+ (var-get inspection-counter) u1))
  )
    (asserts! (is-authorized-inspector) err-unauthorized)
    
    (map-set health-inspections new-id {
      fridge-id: fridge-id,
      inspector: tx-sender,
      inspection-date: stacks-block-height,
      status: status,
      violations-found: violations-found,
      notes: notes,
      next-inspection: (+ stacks-block-height u4320),
      passed: passed
    })
    
    (var-set inspection-counter new-id)
    (ok new-id)
  )
)

(define-public (authorize-inspector (inspector principal))
  (begin
    (asserts! (is-owner) err-owner-only)
    
    (map-set authorized-inspectors inspector {
      authorized: true,
      authorized-at: stacks-block-height
    })
    (ok true)
  )
)

(define-public (revoke-inspector (inspector principal))
  (begin
    (asserts! (is-owner) err-owner-only)
    
    (map-set authorized-inspectors inspector {
      authorized: false,
      authorized-at: stacks-block-height
    })
    (ok true)
  )
)

(define-public (update-safe-temperature-range (min-temp int) (max-temp int))
  (begin
    (asserts! (is-owner) err-owner-only)
    (asserts! (< min-temp max-temp) err-invalid-date)
    
    (var-set min-safe-temp min-temp)
    (var-set max-safe-temp max-temp)
    (ok true)
  )
)

;; title: food-safety-protocol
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

