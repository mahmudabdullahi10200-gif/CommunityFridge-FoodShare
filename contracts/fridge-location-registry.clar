;; fridge-location-registry.clar
;; Map community fridges with capacity levels, temperature monitoring, and operating hours

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-capacity (err u103))
(define-constant err-invalid-temperature (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-fridge-inactive (err u106))

;; Data Variables
(define-data-var fridge-counter uint u0)
(define-data-var total-network-capacity uint u0)

;; Data Maps
(define-map fridges
  uint
  {
    name: (string-ascii 100),
    location: (string-ascii 200),
    host: principal,
    capacity: uint,
    current-level: uint,
    temperature: int,
    min-temp: int,
    max-temp: int,
    operating-hours: (string-ascii 50),
    is-active: bool,
    registration-block: uint,
    last-updated: uint
  }
)

(define-map fridge-operators
  { fridge-id: uint, operator: principal }
  { authorized: bool, added-at: uint }
)

(define-map temperature-logs
  { fridge-id: uint, timestamp: uint }
  { temperature: int, recorded-by: principal }
)

(define-map host-fridges
  principal
  { fridge-ids: (list 50 uint), count: uint }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-fridge-operator (fridge-id uint))
  (let (
    (fridge-opt (map-get? fridges fridge-id))
  )
    (match fridge-opt
      fridge (or 
        (is-eq tx-sender (get host fridge))
        (default-to false (get authorized (map-get? fridge-operators { fridge-id: fridge-id, operator: tx-sender })))
      )
      false
    )
  )
)

;; Read-Only Functions
(define-read-only (get-fridge (fridge-id uint))
  (map-get? fridges fridge-id)
)

(define-read-only (get-fridge-count)
  (var-get fridge-counter)
)

(define-read-only (get-total-network-capacity)
  (var-get total-network-capacity)
)

(define-read-only (get-temperature-log (fridge-id uint) (timestamp uint))
  (map-get? temperature-logs { fridge-id: fridge-id, timestamp: timestamp })
)

(define-read-only (is-operator (fridge-id uint) (operator principal))
  (default-to false (get authorized (map-get? fridge-operators { fridge-id: fridge-id, operator: operator })))
)

(define-read-only (get-host-fridges (host principal))
  (default-to { fridge-ids: (list), count: u0 } (map-get? host-fridges host))
)

(define-read-only (get-fridge-utilization (fridge-id uint))
  (match (map-get? fridges fridge-id)
    fridge 
      (if (> (get capacity fridge) u0)
        (ok (/ (* (get current-level fridge) u100) (get capacity fridge)))
        (err err-invalid-capacity)
      )
    (err err-not-found)
  )
)

(define-read-only (is-fridge-available (fridge-id uint))
  (match (map-get? fridges fridge-id)
    fridge (ok (and 
      (get is-active fridge)
      (< (get current-level fridge) (get capacity fridge))
    ))
    (err err-not-found)
  )
)

;; Public Functions
(define-public (register-fridge (name (string-ascii 100)) (location (string-ascii 200)) (capacity uint) (min-temp int) (max-temp int) (operating-hours (string-ascii 50)))
  (let (
    (new-id (+ (var-get fridge-counter) u1))
    (host-data (default-to { fridge-ids: (list), count: u0 } (map-get? host-fridges tx-sender)))
  )
    (asserts! (> capacity u0) err-invalid-capacity)
    (asserts! (< min-temp max-temp) err-invalid-temperature)
    
    (map-set fridges new-id {
      name: name,
      location: location,
      host: tx-sender,
      capacity: capacity,
      current-level: u0,
      temperature: min-temp,
      min-temp: min-temp,
      max-temp: max-temp,
      operating-hours: operating-hours,
      is-active: true,
      registration-block: stacks-block-height,
      last-updated: stacks-block-height
    })
    
    (map-set host-fridges tx-sender {
      fridge-ids: (unwrap-panic (as-max-len? (append (get fridge-ids host-data) new-id) u50)),
      count: (+ (get count host-data) u1)
    })
    
    (var-set fridge-counter new-id)
    (var-set total-network-capacity (+ (var-get total-network-capacity) capacity))
    (ok new-id)
  )
)

(define-public (update-temperature (fridge-id uint) (new-temp int))
  (let (
    (fridge (unwrap! (map-get? fridges fridge-id) err-not-found))
  )
    (asserts! (is-fridge-operator fridge-id) err-unauthorized)
    (asserts! (get is-active fridge) err-fridge-inactive)
    
    (map-set temperature-logs 
      { fridge-id: fridge-id, timestamp: stacks-block-height }
      { temperature: new-temp, recorded-by: tx-sender }
    )
    
    (map-set fridges fridge-id (merge fridge {
      temperature: new-temp,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (update-capacity-level (fridge-id uint) (new-level uint))
  (let (
    (fridge (unwrap! (map-get? fridges fridge-id) err-not-found))
  )
    (asserts! (is-fridge-operator fridge-id) err-unauthorized)
    (asserts! (get is-active fridge) err-fridge-inactive)
    (asserts! (<= new-level (get capacity fridge)) err-invalid-capacity)
    
    (map-set fridges fridge-id (merge fridge {
      current-level: new-level,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (add-operator (fridge-id uint) (operator principal))
  (let (
    (fridge (unwrap! (map-get? fridges fridge-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get host fridge)) err-unauthorized)
    
    (map-set fridge-operators
      { fridge-id: fridge-id, operator: operator }
      { authorized: true, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (remove-operator (fridge-id uint) (operator principal))
  (let (
    (fridge (unwrap! (map-get? fridges fridge-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get host fridge)) err-unauthorized)
    
    (map-set fridge-operators
      { fridge-id: fridge-id, operator: operator }
      { authorized: false, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (toggle-fridge-status (fridge-id uint))
  (let (
    (fridge (unwrap! (map-get? fridges fridge-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get host fridge)) err-unauthorized)
    
    (map-set fridges fridge-id (merge fridge {
      is-active: (not (get is-active fridge)),
      last-updated: stacks-block-height
    }))
    (ok (not (get is-active fridge)))
  )
)

(define-public (update-fridge-details (fridge-id uint) (name (string-ascii 100)) (location (string-ascii 200)) (operating-hours (string-ascii 50)))
  (let (
    (fridge (unwrap! (map-get? fridges fridge-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get host fridge)) err-unauthorized)
    
    (map-set fridges fridge-id (merge fridge {
      name: name,
      location: location,
      operating-hours: operating-hours,
      last-updated: stacks-block-height
    }))
    (ok true)
  )
)

;; title: fridge-location-registry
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

