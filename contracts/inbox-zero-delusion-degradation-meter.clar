;; Inbox Zero Delusion Degradation Meter
;; Tracks the decline from email organization ambitions to accepting permanent four-digit unread counts

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-PROFILE-NOT-FOUND (err u201))
(define-constant ERR-INVALID-PARAMS (err u202))
(define-constant ERR-MILESTONE-EXISTS (err u203))
(define-constant ERR-CHECKPOINT-NOT-FOUND (err u204))

;; Data variables
(define-data-var total-users uint u0)
(define-data-var total-checkpoints uint u0)
(define-data-var total-milestones-recorded uint u0)

;; Delusion level constants
(define-constant DELUSION-OPTIMISTIC u1)
(define-constant DELUSION-HOPEFUL u2)
(define-constant DELUSION-REALISTIC u3)
(define-constant DELUSION-SKEPTICAL u4)
(define-constant DELUSION-DEFEATED u5)
(define-constant DELUSION-ACCEPTANCE u6)

;; Newsletter category constants
(define-constant CATEGORY-PRODUCTIVITY u1)
(define-constant CATEGORY-WELLNESS u2)
(define-constant CATEGORY-FINANCE u3)
(define-constant CATEGORY-TECH u4)
(define-constant CATEGORY-LIFESTYLE u5)
(define-constant CATEGORY-EDUCATION u6)

;; User delusion profile
(define-map user-profiles
  { user: principal }
  {
    current-delusion-level: uint,
    inbox-zero-attempts: uint,
    highest-unread-count: uint,
    current-unread-count: uint,
    productivity-newsletters-count: uint,
    total-newsletters-accumulated: uint,
    last-inbox-zero-date: uint,
    reality-check-score: uint,
    degradation-start-date: uint
  }
)

;; Degradation checkpoints (periodic measurements)
(define-map degradation-checkpoints
  { checkpoint-id: uint }
  {
    user: principal,
    checkpoint-date: uint,
    delusion-level: uint,
    unread-count: uint,
    newsletters-count: uint,
    productivity-score: uint,
    notes: (string-ascii 300)
  }
)

;; Newsletter accumulation tracking
(define-map newsletter-accumulation
  { user: principal, category: uint }
  {
    count: uint,
    first-subscription-date: uint,
    last-subscription-date: uint,
    peak-enthusiasm-level: uint
  }
)

;; Degradation milestones (significant moments)
(define-map degradation-milestones
  { milestone-id: uint }
  {
    user: principal,
    milestone-date: uint,
    milestone-type: (string-ascii 100),
    previous-delusion-level: uint,
    new-delusion-level: uint,
    trigger-event: (string-ascii 200),
    emotional-impact: uint
  }
)

;; Reality check assessments
(define-map reality-checks
  { user: principal, check-date: uint }
  {
    expected-inbox-state: uint,
    actual-inbox-state: uint,
    gap-score: uint,
    self-awareness-level: uint,
    coping-mechanism: (string-ascii 150)
  }
)

;; Initialize user profile
(define-public (initialize-profile (initial-unread-count uint) (initial-productivity-newsletters uint))
  (let
    (
      (user tx-sender)
    )
    (asserts! (is-none (map-get? user-profiles { user: user })) ERR-INVALID-PARAMS)
    
    ;; Create user profile
    (map-set user-profiles
      { user: user }
      {
        current-delusion-level: DELUSION-OPTIMISTIC,
        inbox-zero-attempts: u0,
        highest-unread-count: initial-unread-count,
        current-unread-count: initial-unread-count,
        productivity-newsletters-count: initial-productivity-newsletters,
        total-newsletters-accumulated: initial-productivity-newsletters,
        last-inbox-zero-date: u0,
        reality-check-score: u0,
        degradation-start-date: stacks-block-height
      }
    )
    
    ;; Create initial checkpoint
    (let
      (
        (checkpoint-id (+ (var-get total-checkpoints) u1))
      )
      (map-set degradation-checkpoints
        { checkpoint-id: checkpoint-id }
        {
          user: user,
          checkpoint-date: stacks-block-height,
          delusion-level: DELUSION-OPTIMISTIC,
          unread-count: initial-unread-count,
          newsletters-count: initial-productivity-newsletters,
          productivity-score: u10,
          notes: "Initial optimism: This time will be different"
        }
      )
      (var-set total-checkpoints checkpoint-id)
    )
    
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Record inbox zero attempt
(define-public (record-inbox-zero-attempt (success bool) (time-to-failure-hours uint))
  (let
    (
      (user tx-sender)
      (current-profile (unwrap! (map-get? user-profiles { user: user }) ERR-PROFILE-NOT-FOUND))
    )
    (map-set user-profiles
      { user: user }
      {
        current-delusion-level: (get current-delusion-level current-profile),
        inbox-zero-attempts: (+ (get inbox-zero-attempts current-profile) u1),
        highest-unread-count: (get highest-unread-count current-profile),
        current-unread-count: (if success u0 (get current-unread-count current-profile)),
        productivity-newsletters-count: (get productivity-newsletters-count current-profile),
        total-newsletters-accumulated: (get total-newsletters-accumulated current-profile),
        last-inbox-zero-date: (if success stacks-block-height (get last-inbox-zero-date current-profile)),
        reality-check-score: (get reality-check-score current-profile),
        degradation-start-date: (get degradation-start-date current-profile)
      }
    )
    
    ;; If failure, potentially trigger delusion degradation
    (if (not success)
      (assess-degradation-trigger user time-to-failure-hours)
      (ok true)
    )
  )
)

;; Update unread count
(define-public (update-unread-count (new-unread-count uint))
  (let
    (
      (user tx-sender)
      (current-profile (unwrap! (map-get? user-profiles { user: user }) ERR-PROFILE-NOT-FOUND))
      (new-highest (max (get highest-unread-count current-profile) new-unread-count))
    )
    (map-set user-profiles
      { user: user }
      {
        current-delusion-level: (get current-delusion-level current-profile),
        inbox-zero-attempts: (get inbox-zero-attempts current-profile),
        highest-unread-count: new-highest,
        current-unread-count: new-unread-count,
        productivity-newsletters-count: (get productivity-newsletters-count current-profile),
        total-newsletters-accumulated: (get total-newsletters-accumulated current-profile),
        last-inbox-zero-date: (get last-inbox-zero-date current-profile),
        reality-check-score: (get reality-check-score current-profile),
        degradation-start-date: (get degradation-start-date current-profile)
      }
    )
    
    ;; Check if unread count triggers degradation milestone
    (if (>= new-unread-count u1000)
      (record-milestone "Four-digit unread count achieved" u8)
      (ok true)
    )
  )
)

;; Add newsletter subscription
(define-public (add-newsletter (category uint) (enthusiasm-level uint))
  (let
    (
      (user tx-sender)
      (current-profile (unwrap! (map-get? user-profiles { user: user }) ERR-PROFILE-NOT-FOUND))
      (is-productivity (is-eq category CATEGORY-PRODUCTIVITY))
    )
    (asserts! (<= category u6) ERR-INVALID-PARAMS)
    (asserts! (<= enthusiasm-level u10) ERR-INVALID-PARAMS)
    
    ;; Update user profile
    (map-set user-profiles
      { user: user }
      {
        current-delusion-level: (get current-delusion-level current-profile),
        inbox-zero-attempts: (get inbox-zero-attempts current-profile),
        highest-unread-count: (get highest-unread-count current-profile),
        current-unread-count: (get current-unread-count current-profile),
        productivity-newsletters-count: (+ (get productivity-newsletters-count current-profile) (if is-productivity u1 u0)),
        total-newsletters-accumulated: (+ (get total-newsletters-accumulated current-profile) u1),
        last-inbox-zero-date: (get last-inbox-zero-date current-profile),
        reality-check-score: (get reality-check-score current-profile),
        degradation-start-date: (get degradation-start-date current-profile)
      }
    )
    
    ;; Update category accumulation
    (let
      (
        (accumulation-key { user: user, category: category })
        (current-accumulation (default-to
          { count: u0, first-subscription-date: stacks-block-height, last-subscription-date: u0, peak-enthusiasm-level: u0 }
          (map-get? newsletter-accumulation accumulation-key)
        ))
      )
      (map-set newsletter-accumulation
        accumulation-key
        {
          count: (+ (get count current-accumulation) u1),
          first-subscription-date: (get first-subscription-date current-accumulation),
          last-subscription-date: stacks-block-height,
          peak-enthusiasm-level: (max (get peak-enthusiasm-level current-accumulation) enthusiasm-level)
        }
      )
    )
    
    (ok true)
  )
)

;; Create degradation checkpoint
(define-public (create-checkpoint (notes (string-ascii 300)))
  (let
    (
      (user tx-sender)
      (checkpoint-id (+ (var-get total-checkpoints) u1))
      (current-profile (unwrap! (map-get? user-profiles { user: user }) ERR-PROFILE-NOT-FOUND))
    )
    (map-set degradation-checkpoints
      { checkpoint-id: checkpoint-id }
      {
        user: user,
        checkpoint-date: stacks-block-height,
        delusion-level: (get current-delusion-level current-profile),
        unread-count: (get current-unread-count current-profile),
        newsletters-count: (get total-newsletters-accumulated current-profile),
        productivity-score: (calculate-productivity-score user),
        notes: notes
      }
    )
    
    (var-set total-checkpoints checkpoint-id)
    (ok checkpoint-id)
  )
)

;; Private function to assess degradation trigger
(define-private (assess-degradation-trigger (user principal) (failure-time-hours uint))
  (let
    (
      (current-profile (unwrap! (map-get? user-profiles { user: user }) ERR-PROFILE-NOT-FOUND))
      (current-level (get current-delusion-level current-profile))
      (attempts (get inbox-zero-attempts current-profile))
      (should-degrade (or (>= attempts u5) (>= failure-time-hours u72)))
    )
    (if (and should-degrade (< current-level DELUSION-ACCEPTANCE))
      (begin
        (map-set user-profiles
          { user: user }
          {
            current-delusion-level: (+ current-level u1),
            inbox-zero-attempts: (get inbox-zero-attempts current-profile),
            highest-unread-count: (get highest-unread-count current-profile),
            current-unread-count: (get current-unread-count current-profile),
            productivity-newsletters-count: (get productivity-newsletters-count current-profile),
            total-newsletters-accumulated: (get total-newsletters-accumulated current-profile),
            last-inbox-zero-date: (get last-inbox-zero-date current-profile),
            reality-check-score: (get reality-check-score current-profile),
            degradation-start-date: (get degradation-start-date current-profile)
          }
        )
        (record-milestone "Inbox zero attempt failure triggered degradation" u5)
      )
      (ok true)
    )
  )
)

;; Private function to record milestone
(define-private (record-milestone (trigger-event (string-ascii 200)) (emotional-impact uint))
  (let
    (
      (user tx-sender)
      (milestone-id (+ (var-get total-milestones-recorded) u1))
      (current-profile (unwrap! (map-get? user-profiles { user: user }) ERR-PROFILE-NOT-FOUND))
    )
    (map-set degradation-milestones
      { milestone-id: milestone-id }
      {
        user: user,
        milestone-date: stacks-block-height,
        milestone-type: "Degradation Event",
        previous-delusion-level: (- (get current-delusion-level current-profile) u1),
        new-delusion-level: (get current-delusion-level current-profile),
        trigger-event: trigger-event,
        emotional-impact: emotional-impact
      }
    )
    
    (var-set total-milestones-recorded milestone-id)
    (ok true)
  )
)

;; Private function to get maximum of two uints
(define-private (max (a uint) (b uint))
  (if (>= a b) a b)
)

;; Private function to calculate productivity score
(define-private (calculate-productivity-score (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles { user: user }) u0))
      (productivity-newsletters (get productivity-newsletters-count profile))
      (total-newsletters (get total-newsletters-accumulated profile))
      (attempts (get inbox-zero-attempts profile))
    )
    (if (is-eq total-newsletters u0)
      u0
      (/ (* productivity-newsletters u10) (+ total-newsletters attempts))
    )
  )
)

;; Read-only functions

;; Get user profile
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

;; Get checkpoint details
(define-read-only (get-checkpoint (checkpoint-id uint))
  (map-get? degradation-checkpoints { checkpoint-id: checkpoint-id })
)

;; Get milestone details
(define-read-only (get-milestone (milestone-id uint))
  (map-get? degradation-milestones { milestone-id: milestone-id })
)

;; Get newsletter accumulation by category
(define-read-only (get-newsletter-accumulation (user principal) (category uint))
  (map-get? newsletter-accumulation { user: user, category: category })
)

;; Get delusion level name
(define-read-only (get-delusion-level-name (level uint))
  (if (is-eq level DELUSION-OPTIMISTIC) "Optimistic: Inbox zero is achievable"
  (if (is-eq level DELUSION-HOPEFUL) "Hopeful: Maybe with the right system"
  (if (is-eq level DELUSION-REALISTIC) "Realistic: It's harder than expected"
  (if (is-eq level DELUSION-SKEPTICAL) "Skeptical: These productivity tips don't work"
  (if (is-eq level DELUSION-DEFEATED) "Defeated: I've given up trying"
  (if (is-eq level DELUSION-ACCEPTANCE) "Acceptance: Four-digit unread counts are normal"
  "Unknown Level"))))))
)

;; Get total system statistics
(define-read-only (get-system-stats)
  {
    total-users: (var-get total-users),
    total-checkpoints: (var-get total-checkpoints),
    total-milestones-recorded: (var-get total-milestones-recorded)
  }
)

;; Calculate degradation progress percentage
(define-read-only (get-degradation-progress (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles { user: user }) (err u0)))
      (current-level (get current-delusion-level profile))
    )
    (ok (/ (* (- current-level u1) u100) u5))
  )
)

;; title: inbox-zero-delusion-degradation-meter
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

