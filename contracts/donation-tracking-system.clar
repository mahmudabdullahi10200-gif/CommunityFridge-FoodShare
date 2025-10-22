;; donation-tracking-system.clar
;; Record food donations, track distribution metrics, and identify high-need areas

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-amount (err u303))
(define-constant err-invalid-fridge (err u304))
(define-constant err-already-claimed (err u305))

;; Data Variables
(define-data-var donation-counter uint u0)
(define-data-var distribution-counter uint u0)
(define-data-var total-donations-weight uint u0)
(define-data-var total-distributed-weight uint u0)

;; Data Maps
(define-map donations
  uint
  {
    donor: principal,
    fridge-id: uint,
    description: (string-ascii 200),
    weight-pounds: uint,
    category: (string-ascii 50),
    donated-at: uint,
    is-perishable: bool,
    estimated-value: uint,
    is-distributed: bool
  }
)

(define-map distributions
  uint
  {
    donation-id: uint,
    fridge-id: uint,
    beneficiary: principal,
    weight-received: uint,
    distributed-at: uint,
    verified: bool
  }
)

(define-map donor-stats
  principal
  {
    total-donations: uint,
    total-weight: uint,
    total-value: uint,
    first-donation: uint,
    last-donation: uint,
    reputation-score: uint
  }
)

(define-map fridge-stats
  uint
  {
    total-received: uint,
    total-distributed: uint,
    unique-donors: uint,
    unique-beneficiaries: uint,
    need-level: (string-ascii 20),
    last-donation: uint,
    average-daily-distribution: uint
  }
)

(define-map high-need-areas
  uint
  {
    area-name: (string-ascii 100),
    fridge-ids: (list 20 uint),
    priority-level: uint,
    last-updated: uint
  }
)

(define-map donation-categories
  (string-ascii 50)
  { total-weight: uint, donation-count: uint }
)

(define-map monthly-metrics
  { month: uint, year: uint }
  {
    total-donations: uint,
    total-weight: uint,
    unique-donors: uint,
    unique-beneficiaries: uint
  }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (calculate-reputation-score (total-donations uint) (total-weight uint))
  (+ total-donations (/ total-weight u10))
)

(define-private (determine-need-level (distribution-rate uint))
  (if (> distribution-rate u80)
    "critical"
    (if (> distribution-rate u50)
      "high"
      (if (> distribution-rate u30)
        "medium"
        "low"
      )
    )
  )
)

;; Read-Only Functions
(define-read-only (get-donation (donation-id uint))
  (map-get? donations donation-id)
)

(define-read-only (get-distribution (distribution-id uint))
  (map-get? distributions distribution-id)
)

(define-read-only (get-donor-stats (donor principal))
  (default-to 
    { total-donations: u0, total-weight: u0, total-value: u0, first-donation: u0, last-donation: u0, reputation-score: u0 }
    (map-get? donor-stats donor)
  )
)

(define-read-only (get-fridge-stats (fridge-id uint))
  (default-to
    { total-received: u0, total-distributed: u0, unique-donors: u0, unique-beneficiaries: u0, need-level: "low", last-donation: u0, average-daily-distribution: u0 }
    (map-get? fridge-stats fridge-id)
  )
)

(define-read-only (get-total-donations)
  (var-get donation-counter)
)

(define-read-only (get-total-weight-donated)
  (var-get total-donations-weight)
)

(define-read-only (get-total-weight-distributed)
  (var-get total-distributed-weight)
)

(define-read-only (get-category-stats (category (string-ascii 50)))
  (default-to { total-weight: u0, donation-count: u0 } (map-get? donation-categories category))
)

(define-read-only (get-monthly-metrics (month uint) (year uint))
  (default-to
    { total-donations: u0, total-weight: u0, unique-donors: u0, unique-beneficiaries: u0 }
    (map-get? monthly-metrics { month: month, year: year })
  )
)

(define-read-only (get-high-need-area (area-id uint))
  (map-get? high-need-areas area-id)
)

(define-read-only (calculate-waste-reduction)
  (ok {
    total-saved: (var-get total-donations-weight),
    distributed: (var-get total-distributed-weight),
    waste-prevented-percentage: (if (> (var-get total-donations-weight) u0)
      (/ (* (var-get total-distributed-weight) u100) (var-get total-donations-weight))
      u0
    )
  })
)

;; Public Functions
(define-public (record-donation (fridge-id uint) (description (string-ascii 200)) (weight-pounds uint) (category (string-ascii 50)) (is-perishable bool) (estimated-value uint))
  (let (
    (new-id (+ (var-get donation-counter) u1))
    (donor-data (get-donor-stats tx-sender))
    (fridge-data (get-fridge-stats fridge-id))
    (category-data (get-category-stats category))
  )
    (asserts! (> weight-pounds u0) err-invalid-amount)
    (asserts! (> fridge-id u0) err-invalid-fridge)
    
    (map-set donations new-id {
      donor: tx-sender,
      fridge-id: fridge-id,
      description: description,
      weight-pounds: weight-pounds,
      category: category,
      donated-at: stacks-block-height,
      is-perishable: is-perishable,
      estimated-value: estimated-value,
      is-distributed: false
    })
    
    (map-set donor-stats tx-sender {
      total-donations: (+ (get total-donations donor-data) u1),
      total-weight: (+ (get total-weight donor-data) weight-pounds),
      total-value: (+ (get total-value donor-data) estimated-value),
      first-donation: (if (is-eq (get first-donation donor-data) u0) stacks-block-height (get first-donation donor-data)),
      last-donation: stacks-block-height,
      reputation-score: (calculate-reputation-score (+ (get total-donations donor-data) u1) (+ (get total-weight donor-data) weight-pounds))
    })
    
    (map-set fridge-stats fridge-id {
      total-received: (+ (get total-received fridge-data) weight-pounds),
      total-distributed: (get total-distributed fridge-data),
      unique-donors: (+ (get unique-donors fridge-data) u1),
      unique-beneficiaries: (get unique-beneficiaries fridge-data),
      need-level: (get need-level fridge-data),
      last-donation: stacks-block-height,
      average-daily-distribution: (get average-daily-distribution fridge-data)
    })
    
    (map-set donation-categories category {
      total-weight: (+ (get total-weight category-data) weight-pounds),
      donation-count: (+ (get donation-count category-data) u1)
    })
    
    (var-set donation-counter new-id)
    (var-set total-donations-weight (+ (var-get total-donations-weight) weight-pounds))
    (ok new-id)
  )
)

(define-public (record-distribution (donation-id uint) (fridge-id uint) (weight-received uint))
  (let (
    (new-id (+ (var-get distribution-counter) u1))
    (donation (unwrap! (map-get? donations donation-id) err-not-found))
    (fridge-data (get-fridge-stats fridge-id))
  )
    (asserts! (> weight-received u0) err-invalid-amount)
    (asserts! (<= weight-received (get weight-pounds donation)) err-invalid-amount)
    
    (map-set distributions new-id {
      donation-id: donation-id,
      fridge-id: fridge-id,
      beneficiary: tx-sender,
      weight-received: weight-received,
      distributed-at: stacks-block-height,
      verified: false
    })
    
    (map-set donations donation-id (merge donation {
      is-distributed: true
    }))
    
    (map-set fridge-stats fridge-id {
      total-received: (get total-received fridge-data),
      total-distributed: (+ (get total-distributed fridge-data) weight-received),
      unique-donors: (get unique-donors fridge-data),
      unique-beneficiaries: (+ (get unique-beneficiaries fridge-data) u1),
      need-level: (determine-need-level (if (> (get total-received fridge-data) u0)
        (/ (* (+ (get total-distributed fridge-data) weight-received) u100) (get total-received fridge-data))
        u0
      )),
      last-donation: (get last-donation fridge-data),
      average-daily-distribution: (get average-daily-distribution fridge-data)
    })
    
    (var-set distribution-counter new-id)
    (var-set total-distributed-weight (+ (var-get total-distributed-weight) weight-received))
    (ok new-id)
  )
)

(define-public (verify-distribution (distribution-id uint))
  (let (
    (distribution (unwrap! (map-get? distributions distribution-id) err-not-found))
  )
    (asserts! (is-owner) err-owner-only)
    
    (map-set distributions distribution-id (merge distribution {
      verified: true
    }))
    (ok true)
  )
)

(define-public (mark-high-need-area (area-id uint) (area-name (string-ascii 100)) (fridge-ids (list 20 uint)) (priority-level uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    
    (map-set high-need-areas area-id {
      area-name: area-name,
      fridge-ids: fridge-ids,
      priority-level: priority-level,
      last-updated: stacks-block-height
    })
    (ok true)
  )
)

(define-public (update-monthly-metrics (month uint) (year uint))
  (let (
    (current-metrics (get-monthly-metrics month year))
  )
    (map-set monthly-metrics { month: month, year: year } {
      total-donations: (var-get donation-counter),
      total-weight: (var-get total-donations-weight),
      unique-donors: (+ (get unique-donors current-metrics) u1),
      unique-beneficiaries: (+ (get unique-beneficiaries current-metrics) u1)
    })
    (ok true)
  )
)

;; title: donation-tracking-system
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

