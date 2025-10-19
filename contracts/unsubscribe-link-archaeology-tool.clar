;; Unsubscribe Link Archaeology Tool
;; Excavates the buried unsubscribe links in newsletters you've been meaning to cancel for 8 months

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SUBSCRIPTION-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMS (err u103))
(define-constant ERR-EXPEDITION-NOT-FOUND (err u104))

;; Data variables
(define-data-var total-subscriptions uint u0)
(define-data-var total-expeditions uint u0)
(define-data-var total-successful-unsubscribes uint u0)

;; Subscription status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-UNSUBSCRIBED u2)
(define-constant STATUS-BURIED u3)
(define-constant STATUS-ARCHAEOLOGICAL-SITE u4)

;; Subscription data structure
(define-map subscriptions 
  { subscriber: principal, subscription-id: uint }
  {
    newsletter-name: (string-ascii 100),
    subscription-date: uint,
    regret-level: uint,
    unsubscribe-attempts: uint,
    status: uint,
    last-expedition-date: uint,
    total-archaeological-time: uint
  }
)

;; Archaeological expedition logs
(define-map expeditions
  { expedition-id: uint }
  {
    archaeologist: principal,
    subscription-id: uint,
    expedition-date: uint,
    time-spent-minutes: uint,
    artifacts-found: uint,
    success: bool,
    notes: (string-ascii 500)
  }
)

;; User statistics
(define-map user-stats
  { user: principal }
  {
    total-subscriptions: uint,
    successful-excavations: uint,
    failed-expeditions: uint,
    total-regret-score: uint,
    archaeological-experience: uint
  }
)

;; Subscription graveyard (successfully unsubscribed)
(define-map subscription-graveyard
  { grave-id: uint }
  {
    former-newsletter: (string-ascii 100),
    burial-date: uint,
    final-regret-score: uint,
    archaeologist: principal,
    epitaph: (string-ascii 200)
  }
)

;; Register a new subscription
(define-public (register-subscription (newsletter-name (string-ascii 100)) (regret-level uint))
  (let
    (
      (subscription-id (+ (var-get total-subscriptions) u1))
      (subscriber tx-sender)
    )
    (asserts! (> (len newsletter-name) u0) ERR-INVALID-PARAMS)
    (asserts! (<= regret-level u10) ERR-INVALID-PARAMS)
    
    ;; Create subscription record
    (map-set subscriptions
      { subscriber: subscriber, subscription-id: subscription-id }
      {
        newsletter-name: newsletter-name,
        subscription-date: stacks-block-height,
        regret-level: regret-level,
        unsubscribe-attempts: u0,
        status: STATUS-ACTIVE,
        last-expedition-date: u0,
        total-archaeological-time: u0
      }
    )
    
    ;; Update counters
    (var-set total-subscriptions subscription-id)
    
    ;; Update user stats
    (let
      (
        (current-stats (default-to 
          { total-subscriptions: u0, successful-excavations: u0, failed-expeditions: u0, total-regret-score: u0, archaeological-experience: u0 }
          (map-get? user-stats { user: subscriber })
        ))
      )
      (map-set user-stats
        { user: subscriber }
        {
          total-subscriptions: (+ (get total-subscriptions current-stats) u1),
          successful-excavations: (get successful-excavations current-stats),
          failed-expeditions: (get failed-expeditions current-stats),
          total-regret-score: (+ (get total-regret-score current-stats) regret-level),
          archaeological-experience: (get archaeological-experience current-stats)
        }
      )
    )
    
    (ok subscription-id)
  )
)

;; Start an archaeological expedition to find unsubscribe links
(define-public (start-expedition (subscription-id uint) (estimated-time-minutes uint))
  (let
    (
      (expedition-id (+ (var-get total-expeditions) u1))
      (archaeologist tx-sender)
      (subscription-key { subscriber: tx-sender, subscription-id: subscription-id })
    )
    (asserts! (is-some (map-get? subscriptions subscription-key)) ERR-SUBSCRIPTION-NOT-FOUND)
    (asserts! (> estimated-time-minutes u0) ERR-INVALID-PARAMS)
    
    ;; Create expedition record
    (map-set expeditions
      { expedition-id: expedition-id }
      {
        archaeologist: archaeologist,
        subscription-id: subscription-id,
        expedition-date: stacks-block-height,
        time-spent-minutes: estimated-time-minutes,
        artifacts-found: u0,
        success: false,
        notes: ""
      }
    )
    
    ;; Update subscription status to archaeological site
    (let
      (
        (current-sub (unwrap! (map-get? subscriptions subscription-key) ERR-SUBSCRIPTION-NOT-FOUND))
      )
      (map-set subscriptions
        subscription-key
        {
          newsletter-name: (get newsletter-name current-sub),
          subscription-date: (get subscription-date current-sub),
          regret-level: (get regret-level current-sub),
          unsubscribe-attempts: (+ (get unsubscribe-attempts current-sub) u1),
          status: STATUS-ARCHAEOLOGICAL-SITE,
          last-expedition-date: stacks-block-height,
          total-archaeological-time: (+ (get total-archaeological-time current-sub) estimated-time-minutes)
        }
      )
    )
    
    (var-set total-expeditions expedition-id)
    (ok expedition-id)
  )
)

;; Complete an expedition with results
(define-public (complete-expedition (expedition-id uint) (artifacts-found uint) (success bool) (notes (string-ascii 500)))
  (let
    (
      (expedition-key { expedition-id: expedition-id })
      (expedition (unwrap! (map-get? expeditions expedition-key) ERR-EXPEDITION-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get archaeologist expedition)) ERR-NOT-AUTHORIZED)
    
    ;; Update expedition record
    (map-set expeditions
      expedition-key
      {
        archaeologist: (get archaeologist expedition),
        subscription-id: (get subscription-id expedition),
        expedition-date: (get expedition-date expedition),
        time-spent-minutes: (get time-spent-minutes expedition),
        artifacts-found: artifacts-found,
        success: success,
        notes: notes
      }
    )
    
    ;; Update subscription status based on success
    (let
      (
        (subscription-key { subscriber: tx-sender, subscription-id: (get subscription-id expedition) })
        (current-sub (unwrap! (map-get? subscriptions subscription-key) ERR-SUBSCRIPTION-NOT-FOUND))
        (new-status (if success STATUS-UNSUBSCRIBED STATUS-BURIED))
      )
      (map-set subscriptions
        subscription-key
        {
          newsletter-name: (get newsletter-name current-sub),
          subscription-date: (get subscription-date current-sub),
          regret-level: (get regret-level current-sub),
          unsubscribe-attempts: (get unsubscribe-attempts current-sub),
          status: new-status,
          last-expedition-date: (get last-expedition-date current-sub),
          total-archaeological-time: (get total-archaeological-time current-sub)
        }
      )
      
      ;; If successful, add to graveyard and update counters
      (if success
        (begin
          (var-set total-successful-unsubscribes (+ (var-get total-successful-unsubscribes) u1))
          (bury-subscription subscription-key current-sub)
        )
        (ok true)
      )
    )
  )
)

;; Private function to bury a successfully unsubscribed newsletter
(define-private (bury-subscription (subscription-key { subscriber: principal, subscription-id: uint }) (subscription-data { newsletter-name: (string-ascii 100), subscription-date: uint, regret-level: uint, unsubscribe-attempts: uint, status: uint, last-expedition-date: uint, total-archaeological-time: uint }))
  (let
    (
      (grave-id (+ (var-get total-successful-unsubscribes) u1))
    )
    (map-set subscription-graveyard
      { grave-id: grave-id }
      {
        former-newsletter: (get newsletter-name subscription-data),
        burial-date: stacks-block-height,
        final-regret-score: (get regret-level subscription-data),
        archaeologist: (get subscriber subscription-key),
        epitaph: "Successfully excavated from the depths of inbox despair"
      }
    )
    (ok true)
  )
)

;; Update regret level for a subscription
(define-public (update-regret-level (subscription-id uint) (new-regret-level uint))
  (let
    (
      (subscription-key { subscriber: tx-sender, subscription-id: subscription-id })
      (current-sub (unwrap! (map-get? subscriptions subscription-key) ERR-SUBSCRIPTION-NOT-FOUND))
    )
    (asserts! (<= new-regret-level u10) ERR-INVALID-PARAMS)
    
    (map-set subscriptions
      subscription-key
      {
        newsletter-name: (get newsletter-name current-sub),
        subscription-date: (get subscription-date current-sub),
        regret-level: new-regret-level,
        unsubscribe-attempts: (get unsubscribe-attempts current-sub),
        status: (get status current-sub),
        last-expedition-date: (get last-expedition-date current-sub),
        total-archaeological-time: (get total-archaeological-time current-sub)
      }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get subscription details
(define-read-only (get-subscription (subscriber principal) (subscription-id uint))
  (map-get? subscriptions { subscriber: subscriber, subscription-id: subscription-id })
)

;; Get expedition details
(define-read-only (get-expedition (expedition-id uint))
  (map-get? expeditions { expedition-id: expedition-id })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (default-to
    { total-subscriptions: u0, successful-excavations: u0, failed-expeditions: u0, total-regret-score: u0, archaeological-experience: u0 }
    (map-get? user-stats { user: user })
  )
)

;; Get graveyard entry
(define-read-only (get-grave (grave-id uint))
  (map-get? subscription-graveyard { grave-id: grave-id })
)

;; Get total statistics
(define-read-only (get-total-stats)
  {
    total-subscriptions: (var-get total-subscriptions),
    total-expeditions: (var-get total-expeditions),
    total-successful-unsubscribes: (var-get total-successful-unsubscribes)
  }
)

;; Calculate success rate
(define-read-only (get-success-rate)
  (if (is-eq (var-get total-expeditions) u0)
    u0
    (/ (* (var-get total-successful-unsubscribes) u100) (var-get total-expeditions))
  )
)

;; title: unsubscribe-link-archaeology-tool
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

