;; contributor-reward-tokens.clar
;; Incentivize food donors, fridge hosts, and volunteers maintaining food safety standards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-insufficient-balance (err u402))
(define-constant err-invalid-amount (err u403))
(define-constant err-unauthorized (err u404))
(define-constant err-already-claimed (err u405))
(define-constant err-too-soon (err u406))

;; Token configuration
(define-constant token-name "Community Fridge Token")
(define-constant token-symbol "CFT")
(define-constant token-decimals u6)

;; Reward amounts
(define-constant reward-donation u100)
(define-constant reward-hosting u50)
(define-constant reward-volunteer u75)
(define-constant reward-inspection u150)
(define-constant reward-temperature-check u25)

;; Data Variables
(define-data-var total-supply uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var reward-pool uint u1000000)

;; Data Maps
(define-map balances
  principal
  uint
)

(define-map contributor-roles
  principal
  {
    is-donor: bool,
    is-host: bool,
    is-volunteer: bool,
    is-inspector: bool,
    joined-at: uint
  }
)

(define-map reward-history
  { contributor: principal, activity-id: uint }
  {
    amount: uint,
    activity-type: (string-ascii 50),
    awarded-at: uint,
    claimed: bool
  }
)

(define-map contribution-stats
  principal
  {
    total-earned: uint,
    total-claimed: uint,
    donations-count: uint,
    hosting-days: uint,
    volunteer-hours: uint,
    inspections-count: uint,
    last-activity: uint,
    reputation-tier: (string-ascii 20)
  }
)

(define-map pending-rewards
  principal
  uint
)

(define-map activity-multipliers
  (string-ascii 50)
  uint
)

(define-map monthly-leaderboard
  { month: uint, year: uint, rank: uint }
  { contributor: principal, total-points: uint }
)

(define-map staking-info
  principal
  {
    staked-amount: uint,
    staked-at: uint,
    unlock-height: uint,
    rewards-earned: uint
  }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (calculate-tier (total-earned uint))
  (if (>= total-earned u10000)
    "platinum"
    (if (>= total-earned u5000)
      "gold"
      (if (>= total-earned u1000)
        "silver"
        "bronze"
      )
    )
  )
)

(define-private (get-multiplier (activity-type (string-ascii 50)))
  (default-to u100 (map-get? activity-multipliers activity-type))
)

;; Read-Only Functions
(define-read-only (get-balance (account principal))
  (default-to u0 (map-get? balances account))
)

(define-read-only (get-total-supply)
  (var-get total-supply)
)

(define-read-only (get-contributor-roles (contributor principal))
  (default-to
    { is-donor: false, is-host: false, is-volunteer: false, is-inspector: false, joined-at: u0 }
    (map-get? contributor-roles contributor)
  )
)

(define-read-only (get-contribution-stats (contributor principal))
  (default-to
    { total-earned: u0, total-claimed: u0, donations-count: u0, hosting-days: u0, volunteer-hours: u0, inspections-count: u0, last-activity: u0, reputation-tier: "bronze" }
    (map-get? contribution-stats contributor)
  )
)

(define-read-only (get-pending-rewards (contributor principal))
  (default-to u0 (map-get? pending-rewards contributor))
)

(define-read-only (get-reward-history (contributor principal) (activity-id uint))
  (map-get? reward-history { contributor: contributor, activity-id: activity-id })
)

(define-read-only (get-staking-info (staker principal))
  (map-get? staking-info staker)
)

(define-read-only (get-total-rewards-distributed)
  (var-get total-rewards-distributed)
)

(define-read-only (get-reward-pool-balance)
  (var-get reward-pool)
)

(define-read-only (get-token-info)
  (ok {
    name: token-name,
    symbol: token-symbol,
    decimals: token-decimals,
    total-supply: (var-get total-supply)
  })
)

;; Public Functions
(define-public (register-contributor (role (string-ascii 20)))
  (let (
    (existing-roles (get-contributor-roles tx-sender))
  )
    (map-set contributor-roles tx-sender {
      is-donor: (or (get is-donor existing-roles) (is-eq role "donor")),
      is-host: (or (get is-host existing-roles) (is-eq role "host")),
      is-volunteer: (or (get is-volunteer existing-roles) (is-eq role "volunteer")),
      is-inspector: (or (get is-inspector existing-roles) (is-eq role "inspector")),
      joined-at: (if (is-eq (get joined-at existing-roles) u0) stacks-block-height (get joined-at existing-roles))
    })
    (ok true)
  )
)

(define-public (award-donation-reward (donor principal) (activity-id uint))
  (let (
    (current-pending (get-pending-rewards donor))
    (stats (get-contribution-stats donor))
    (multiplier (get-multiplier "donation"))
    (reward-amount (/ (* reward-donation multiplier) u100))
  )
    (asserts! (is-owner) err-owner-only)
    
    (map-set reward-history { contributor: donor, activity-id: activity-id } {
      amount: reward-amount,
      activity-type: "donation",
      awarded-at: stacks-block-height,
      claimed: false
    })
    
    (map-set pending-rewards donor (+ current-pending reward-amount))
    
    (map-set contribution-stats donor {
      total-earned: (+ (get total-earned stats) reward-amount),
      total-claimed: (get total-claimed stats),
      donations-count: (+ (get donations-count stats) u1),
      hosting-days: (get hosting-days stats),
      volunteer-hours: (get volunteer-hours stats),
      inspections-count: (get inspections-count stats),
      last-activity: stacks-block-height,
      reputation-tier: (calculate-tier (+ (get total-earned stats) reward-amount))
    })
    
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (ok reward-amount)
  )
)

(define-public (award-hosting-reward (host principal) (days uint))
  (let (
    (current-pending (get-pending-rewards host))
    (stats (get-contribution-stats host))
    (reward-amount (* reward-hosting days))
  )
    (asserts! (is-owner) err-owner-only)
    
    (map-set pending-rewards host (+ current-pending reward-amount))
    
    (map-set contribution-stats host {
      total-earned: (+ (get total-earned stats) reward-amount),
      total-claimed: (get total-claimed stats),
      donations-count: (get donations-count stats),
      hosting-days: (+ (get hosting-days stats) days),
      volunteer-hours: (get volunteer-hours stats),
      inspections-count: (get inspections-count stats),
      last-activity: stacks-block-height,
      reputation-tier: (calculate-tier (+ (get total-earned stats) reward-amount))
    })
    
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (ok reward-amount)
  )
)

(define-public (award-volunteer-reward (volunteer principal) (hours uint) (activity-id uint))
  (let (
    (current-pending (get-pending-rewards volunteer))
    (stats (get-contribution-stats volunteer))
    (reward-amount (* reward-volunteer hours))
  )
    (asserts! (is-owner) err-owner-only)
    
    (map-set reward-history { contributor: volunteer, activity-id: activity-id } {
      amount: reward-amount,
      activity-type: "volunteer",
      awarded-at: stacks-block-height,
      claimed: false
    })
    
    (map-set pending-rewards volunteer (+ current-pending reward-amount))
    
    (map-set contribution-stats volunteer {
      total-earned: (+ (get total-earned stats) reward-amount),
      total-claimed: (get total-claimed stats),
      donations-count: (get donations-count stats),
      hosting-days: (get hosting-days stats),
      volunteer-hours: (+ (get volunteer-hours stats) hours),
      inspections-count: (get inspections-count stats),
      last-activity: stacks-block-height,
      reputation-tier: (calculate-tier (+ (get total-earned stats) reward-amount))
    })
    
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (ok reward-amount)
  )
)

(define-public (claim-rewards)
  (let (
    (pending (get-pending-rewards tx-sender))
    (current-balance (get-balance tx-sender))
    (stats (get-contribution-stats tx-sender))
  )
    (asserts! (> pending u0) err-invalid-amount)
    (asserts! (>= (var-get reward-pool) pending) err-insufficient-balance)
    
    (map-set balances tx-sender (+ current-balance pending))
    (map-set pending-rewards tx-sender u0)
    
    (map-set contribution-stats tx-sender (merge stats {
      total-claimed: (+ (get total-claimed stats) pending)
    }))
    
    (var-set total-supply (+ (var-get total-supply) pending))
    (var-set reward-pool (- (var-get reward-pool) pending))
    (ok pending)
  )
)

(define-public (stake-tokens (amount uint) (lock-blocks uint))
  (let (
    (current-balance (get-balance tx-sender))
  )
    (asserts! (>= current-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set balances tx-sender (- current-balance amount))
    
    (map-set staking-info tx-sender {
      staked-amount: amount,
      staked-at: stacks-block-height,
      unlock-height: (+ stacks-block-height lock-blocks),
      rewards-earned: u0
    })
    (ok true)
  )
)

(define-public (unstake-tokens)
  (let (
    (stake-info (unwrap! (map-get? staking-info tx-sender) err-not-found))
    (current-balance (get-balance tx-sender))
  )
    (asserts! (>= stacks-block-height (get unlock-height stake-info)) err-too-soon)
    
    (map-set balances tx-sender (+ current-balance (get staked-amount stake-info)))
    (map-delete staking-info tx-sender)
    (ok (get staked-amount stake-info))
  )
)

(define-public (set-activity-multiplier (activity-type (string-ascii 50)) (multiplier uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    
    (map-set activity-multipliers activity-type multiplier)
    (ok true)
  )
)

(define-public (add-to-reward-pool (amount uint))
  (begin
    (asserts! (is-owner) err-owner-only)
    
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok true)
  )
)

;; title: contributor-reward-tokens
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

