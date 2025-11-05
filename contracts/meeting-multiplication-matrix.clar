;; title: meeting-multiplication-matrix
;; version: 1.0.0
;; summary: Models how one sync produces three follow-ups and a postmortem
;; description: Tracks meeting chains and calculates multiplication factors,
;;              providing insights into how initial meetings spawn subsequent gatherings.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-meeting (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-duration (err u105))
(define-constant err-invalid-participants (err u106))

;; Data Variables
(define-data-var meeting-counter uint u0)
(define-data-var total-meetings-created uint u0)
(define-data-var total-time-spent uint u0)

;; Data Maps
(define-map meetings
  uint
  {
    title: (string-ascii 100),
    duration: uint,
    participants: uint,
    parent-meeting: (optional uint),
    spawn-count: uint,
    creator: principal,
    block-height: uint,
    status: (string-ascii 20)
  }
)

(define-map meeting-children
  { parent-id: uint, child-index: uint }
  uint
)

(define-map user-meetings
  { user: principal, meeting-index: uint }
  uint
)

(define-map user-meeting-count
  principal
  uint
)

(define-map meeting-notes
  uint
  (string-ascii 500)
)

(define-map meeting-tags
  { meeting-id: uint, tag: (string-ascii 50) }
  bool
)

;; Private Functions

(define-private (increment-meeting-counter)
  (let ((current (var-get meeting-counter)))
    (var-set meeting-counter (+ current u1))
    current
  )
)

(define-private (add-to-user-meetings (user principal) (meeting-id uint))
  (let (
    (user-count (default-to u0 (map-get? user-meeting-count user)))
  )
    (map-set user-meetings { user: user, meeting-index: user-count } meeting-id)
    (map-set user-meeting-count user (+ user-count u1))
    true
  )
)

(define-private (calculate-total-chain-time (meeting-id uint))
  (match (map-get? meetings meeting-id)
    meeting-data
    (let (
      (base-duration (get duration meeting-data))
      (children-time (get-children-total-time meeting-id (get spawn-count meeting-data)))
    )
      (+ base-duration children-time)
    )
    u0
  )
)

(define-private (get-children-total-time (parent-id uint) (spawn-count uint))
  (fold + (map get-child-time (generate-indices spawn-count)) u0)
)

(define-private (get-child-time (child-index uint))
  u0
)

(define-private (generate-indices (count uint))
  (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
)

;; Public Functions

(define-public (create-meeting (title (string-ascii 100)) (duration uint) (participants uint))
  (let (
    (meeting-id (increment-meeting-counter))
  )
    (asserts! (> duration u0) err-invalid-duration)
    (asserts! (> participants u0) err-invalid-participants)
    (asserts! (<= (len title) u100) err-invalid-meeting)
    
    (map-set meetings meeting-id {
      title: title,
      duration: duration,
      participants: participants,
      parent-meeting: none,
      spawn-count: u0,
      creator: tx-sender,
      block-height: stacks-block-height,
      status: "scheduled"
    })
    
    (add-to-user-meetings tx-sender meeting-id)
    (var-set total-meetings-created (+ (var-get total-meetings-created) u1))
    (var-set total-time-spent (+ (var-get total-time-spent) (* duration participants)))
    
    (ok meeting-id)
  )
)

(define-public (spawn-followup (parent-id uint) (title (string-ascii 100)) (duration uint))
  (let (
    (parent-meeting (unwrap! (map-get? meetings parent-id) err-not-found))
    (meeting-id (increment-meeting-counter))
    (current-spawn-count (get spawn-count parent-meeting))
  )
    (asserts! (> duration u0) err-invalid-duration)
    (asserts! (<= (len title) u100) err-invalid-meeting)
    
    (map-set meetings meeting-id {
      title: title,
      duration: duration,
      participants: (get participants parent-meeting),
      parent-meeting: (some parent-id),
      spawn-count: u0,
      creator: tx-sender,
      block-height: stacks-block-height,
      status: "scheduled"
    })
    
    (map-set meeting-children 
      { parent-id: parent-id, child-index: current-spawn-count }
      meeting-id
    )
    
    (map-set meetings parent-id 
      (merge parent-meeting { spawn-count: (+ current-spawn-count u1) })
    )
    
    (add-to-user-meetings tx-sender meeting-id)
    (var-set total-meetings-created (+ (var-get total-meetings-created) u1))
    (var-set total-time-spent (+ (var-get total-time-spent) (* duration (get participants parent-meeting))))
    
    (ok meeting-id)
  )
)

(define-public (update-meeting-status (meeting-id uint) (new-status (string-ascii 20)))
  (let (
    (meeting-data (unwrap! (map-get? meetings meeting-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator meeting-data)) err-unauthorized)
    
    (map-set meetings meeting-id (merge meeting-data { status: new-status }))
    (ok true)
  )
)

(define-public (add-meeting-note (meeting-id uint) (note (string-ascii 500)))
  (let (
    (meeting-data (unwrap! (map-get? meetings meeting-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator meeting-data)) err-unauthorized)
    (map-set meeting-notes meeting-id note)
    (ok true)
  )
)

(define-public (tag-meeting (meeting-id uint) (tag (string-ascii 50)))
  (let (
    (meeting-data (unwrap! (map-get? meetings meeting-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator meeting-data)) err-unauthorized)
    (map-set meeting-tags { meeting-id: meeting-id, tag: tag } true)
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-meeting (meeting-id uint))
  (map-get? meetings meeting-id)
)

(define-read-only (get-meeting-note (meeting-id uint))
  (map-get? meeting-notes meeting-id)
)

(define-read-only (has-tag (meeting-id uint) (tag (string-ascii 50)))
  (default-to false (map-get? meeting-tags { meeting-id: meeting-id, tag: tag }))
)

(define-read-only (get-child-meeting (parent-id uint) (child-index uint))
  (map-get? meeting-children { parent-id: parent-id, child-index: child-index })
)

(define-read-only (get-multiplication-factor (meeting-id uint))
  (match (map-get? meetings meeting-id)
    meeting-data
    (ok (+ u1 (get spawn-count meeting-data)))
    err-not-found
  )
)

(define-read-only (get-chain-total-time (meeting-id uint))
  (ok (calculate-total-chain-time meeting-id))
)

(define-read-only (get-user-meeting (user principal) (meeting-index uint))
  (map-get? user-meetings { user: user, meeting-index: meeting-index })
)

(define-read-only (get-user-meeting-count (user principal))
  (ok (default-to u0 (map-get? user-meeting-count user)))
)

(define-read-only (get-total-meetings)
  (ok (var-get total-meetings-created))
)

(define-read-only (get-total-time-spent)
  (ok (var-get total-time-spent))
)

(define-read-only (get-meeting-efficiency (meeting-id uint))
  (match (map-get? meetings meeting-id)
    meeting-data
    (let (
      (spawn-count (get spawn-count meeting-data))
      (base-duration (get duration meeting-data))
    )
      (if (is-eq spawn-count u0)
        (ok u100)
        (ok (/ (* u100 base-duration) (+ base-duration (* spawn-count base-duration))))
      )
    )
    err-not-found
  )
)

(define-read-only (get-contract-stats)
  (ok {
    total-meetings: (var-get total-meetings-created),
    total-time-spent: (var-get total-time-spent),
    next-meeting-id: (var-get meeting-counter)
  })
)

