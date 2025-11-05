;; title: focus-time-evaporation-engine
;; version: 1.0.0
;; summary: Predicts how deep work dissolves upon Slack activity
;; description: Monitors focus time blocks and models the impact of interruptions
;;              on productivity, calculating evaporation rates.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-block (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-duration (err u204))
(define-constant err-already-completed (err u205))
(define-constant err-no-time-remaining (err u206))

(define-constant max-protection-level u10)
(define-constant interruption-base-cost u5)
(define-constant context-switch-penalty u15)

;; Data Variables
(define-data-var block-counter uint u0)
(define-data-var total-blocks-created uint u0)
(define-data-var total-focus-time-allocated uint u0)
(define-data-var total-focus-time-lost uint u0)
(define-data-var total-interruptions uint u0)

;; Data Maps
(define-map focus-blocks
  uint
  {
    duration: uint,
    protection-level: uint,
    interruption-count: uint,
    remaining-time: uint,
    owner: principal,
    start-block: uint,
    status: (string-ascii 20),
    category: (string-ascii 50)
  }
)

(define-map interruptions
  { block-id: uint, interruption-index: uint }
  {
    source: (string-ascii 50),
    time-cost: uint,
    block-height: uint,
    severity: uint
  }
)

(define-map user-focus-blocks
  { user: principal, block-index: uint }
  uint
)

(define-map user-block-count
  principal
  uint
)

(define-map block-goals
  uint
  (string-ascii 200)
)

(define-map daily-stats
  { user: principal, day: uint }
  {
    blocks-created: uint,
    total-interruptions: uint,
    focus-time-preserved: uint
  }
)

(define-map productivity-scores
  uint
  uint
)

;; Private Functions

(define-private (increment-block-counter)
  (let ((current (var-get block-counter)))
    (var-set block-counter (+ current u1))
    current
  )
)

(define-private (add-to-user-blocks (user principal) (block-id uint))
  (let (
    (user-count (default-to u0 (map-get? user-block-count user)))
  )
    (map-set user-focus-blocks { user: user, block-index: user-count } block-id)
    (map-set user-block-count user (+ user-count u1))
    true
  )
)

(define-private (calculate-interruption-cost (protection-level uint) (severity uint))
  (let (
    (base-cost (+ interruption-base-cost context-switch-penalty))
    (protection-discount (/ (* base-cost protection-level) max-protection-level))
    (severity-multiplier (+ u1 severity))
  )
    (* (- base-cost protection-discount) severity-multiplier)
  )
)

(define-private (calculate-evaporation-rate (block-id uint))
  (match (map-get? focus-blocks block-id)
    block-data
    (let (
      (initial-duration (get duration block-data))
      (remaining-time (get remaining-time block-data))
    )
      (if (is-eq initial-duration u0)
        u0
        (/ (* (- initial-duration remaining-time) u100) initial-duration)
      )
    )
    u0
  )
)

(define-private (update-daily-stats (user principal) (day uint) (interruptions-added uint))
  (let (
    (current-stats (default-to 
      { blocks-created: u0, total-interruptions: u0, focus-time-preserved: u0 }
      (map-get? daily-stats { user: user, day: day })
    ))
  )
    (map-set daily-stats { user: user, day: day }
      (merge current-stats {
        total-interruptions: (+ (get total-interruptions current-stats) interruptions-added)
      })
    )
    true
  )
)

(define-private (calculate-productivity-score (block-id uint))
  (match (map-get? focus-blocks block-id)
    block-data
    (let (
      (evaporation-rate (calculate-evaporation-rate block-id))
      (protection (get protection-level block-data))
    )
      (- u100 (/ evaporation-rate (+ u1 protection)))
    )
    u0
  )
)

;; Public Functions

(define-public (register-focus-block (duration uint) (category (string-ascii 50)))
  (let (
    (block-id (increment-block-counter))
    (protection-level u5)
  )
    (asserts! (> duration u0) err-invalid-duration)
    (asserts! (<= (len category) u50) err-invalid-block)
    
    (map-set focus-blocks block-id {
      duration: duration,
      protection-level: protection-level,
      interruption-count: u0,
      remaining-time: duration,
      owner: tx-sender,
      start-block: stacks-block-height,
      status: "active",
      category: category
    })
    
    (add-to-user-blocks tx-sender block-id)
    (var-set total-blocks-created (+ (var-get total-blocks-created) u1))
    (var-set total-focus-time-allocated (+ (var-get total-focus-time-allocated) duration))
    
    (ok block-id)
  )
)

(define-public (record-interruption (block-id uint) (source (string-ascii 50)) (severity uint))
  (let (
    (block-data (unwrap! (map-get? focus-blocks block-id) err-not-found))
    (interruption-index (get interruption-count block-data))
    (time-cost (calculate-interruption-cost (get protection-level block-data) severity))
    (new-remaining-time (if (>= (get remaining-time block-data) time-cost)
                          (- (get remaining-time block-data) time-cost)
                          u0))
  )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    (asserts! (not (is-eq (get status block-data) "completed")) err-already-completed)
    (asserts! (> (get remaining-time block-data) u0) err-no-time-remaining)
    
    (map-set interruptions 
      { block-id: block-id, interruption-index: interruption-index }
      {
        source: source,
        time-cost: time-cost,
        block-height: stacks-block-height,
        severity: severity
      }
    )
    
    (map-set focus-blocks block-id
      (merge block-data {
        interruption-count: (+ interruption-index u1),
        remaining-time: new-remaining-time,
        status: (if (is-eq new-remaining-time u0) "evaporated" "active")
      })
    )
    
    (var-set total-interruptions (+ (var-get total-interruptions) u1))
    (var-set total-focus-time-lost (+ (var-get total-focus-time-lost) time-cost))
    
    (ok time-cost)
  )
)

(define-public (complete-focus-block (block-id uint))
  (let (
    (block-data (unwrap! (map-get? focus-blocks block-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    (asserts! (not (is-eq (get status block-data) "completed")) err-already-completed)
    
    (map-set focus-blocks block-id (merge block-data { status: "completed" }))
    (map-set productivity-scores block-id (calculate-productivity-score block-id))
    
    (ok true)
  )
)

(define-public (set-protection-level (block-id uint) (new-level uint))
  (let (
    (block-data (unwrap! (map-get? focus-blocks block-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    (asserts! (<= new-level max-protection-level) err-invalid-block)
    
    (map-set focus-blocks block-id (merge block-data { protection-level: new-level }))
    (ok true)
  )
)

(define-public (add-block-goal (block-id uint) (goal (string-ascii 200)))
  (let (
    (block-data (unwrap! (map-get? focus-blocks block-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner block-data)) err-unauthorized)
    (map-set block-goals block-id goal)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-focus-block (block-id uint))
  (map-get? focus-blocks block-id)
)

(define-read-only (get-block-goal (block-id uint))
  (map-get? block-goals block-id)
)

(define-read-only (get-interruption (block-id uint) (interruption-index uint))
  (map-get? interruptions { block-id: block-id, interruption-index: interruption-index })
)

(define-read-only (get-evaporation-rate (block-id uint))
  (ok (calculate-evaporation-rate block-id))
)

(define-read-only (get-productivity-score (block-id uint))
  (ok (default-to u0 (map-get? productivity-scores block-id)))
)

(define-read-only (get-user-block (user principal) (block-index uint))
  (map-get? user-focus-blocks { user: user, block-index: block-index })
)

(define-read-only (get-user-block-count (user principal))
  (ok (default-to u0 (map-get? user-block-count user)))
)

(define-read-only (get-daily-stats (user principal) (day uint))
  (ok (map-get? daily-stats { user: user, day: day }))
)

(define-read-only (get-total-blocks)
  (ok (var-get total-blocks-created))
)

(define-read-only (get-total-focus-time-allocated)
  (ok (var-get total-focus-time-allocated))
)

(define-read-only (get-total-focus-time-lost)
  (ok (var-get total-focus-time-lost))
)

(define-read-only (get-total-interruptions)
  (ok (var-get total-interruptions))
)

(define-read-only (get-focus-preservation-rate)
  (let (
    (allocated (var-get total-focus-time-allocated))
    (lost (var-get total-focus-time-lost))
  )
    (if (is-eq allocated u0)
      (ok u100)
      (ok (/ (* (- allocated lost) u100) allocated))
    )
  )
)

(define-read-only (get-contract-stats)
  (ok {
    total-blocks: (var-get total-blocks-created),
    total-focus-time-allocated: (var-get total-focus-time-allocated),
    total-focus-time-lost: (var-get total-focus-time-lost),
    total-interruptions: (var-get total-interruptions),
    next-block-id: (var-get block-counter)
  })
)

(define-read-only (estimate-interruption-impact (protection-level uint) (severity uint))
  (ok (calculate-interruption-cost protection-level severity))
)

