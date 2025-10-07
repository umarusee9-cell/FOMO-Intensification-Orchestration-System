;; title: friend-success-notification-bombardment-service
;; version: 1.0.0
;; summary: Ensures you see every promotion, vacation, and life milestone of everyone you've ever met
;; description: Intelligent event aggregation and automated notification system for social comparison acceleration

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u401))
(define-constant ERR_INVALID_ACHIEVEMENT (err u402))
(define-constant ERR_ALREADY_EXISTS (err u403))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_PARAMETERS (err u405))
(define-constant ERR_INSUFFICIENT_BALANCE (err u406))
(define-constant MAX_ACHIEVEMENT_LENGTH u200)
(define-constant MAX_DESCRIPTION_LENGTH u500)
(define-constant NOTIFICATION_FEE u1000)
(define-constant ACHIEVEMENT_REWARD u500)
(define-constant MIN_IMPACT_SCORE u1)
(define-constant MAX_IMPACT_SCORE u100)

;; data vars
(define-data-var next-achievement-id uint u1)
(define-data-var total-users uint u0)
(define-data-var total-achievements uint u0)
(define-data-var contract-balance uint u0)
(define-data-var system-active bool true)

;; data maps
(define-map friends principal bool)
(define-map achievements 
  { user: principal, achievement-id: uint }
  {
    title: (string-ascii 200),
    description: (string-ascii 500),
    achievement-type: (string-ascii 50),
    impact-score: uint,
    timestamp: uint,
    verified: bool,
    notification-count: uint
  }
)

(define-map user-stats
  principal
  {
    total-achievements: uint,
    total-impact-score: uint,
    notifications-sent: uint,
    notifications-received: uint,
    last-achievement-date: uint,
    reputation-score: uint
  }
)

(define-map achievement-notifications
  { achievement-id: uint, notified-user: principal }
  {
    notification-date: uint,
    viewed: bool,
    reaction: (string-ascii 20),
    fomo-level: uint
  }
)

(define-map social-comparison
  { user1: principal, user2: principal }
  {
    comparison-score: uint,
    last-updated: uint,
    achievement-gap: uint,
    mutual-friend: bool
  }
)

(define-map notification-settings
  principal
  {
    enable-promotions: bool,
    enable-vacations: bool,
    enable-milestones: bool,
    enable-purchases: bool,
    notification-frequency: uint,
    fomo-threshold: uint
  }
)

;; public functions
(define-public (add-friend (friend principal))
  (begin
    (asserts! (not (is-eq tx-sender friend)) ERR_INVALID_PARAMETERS)
    (asserts! (is-none (map-get? friends friend)) ERR_ALREADY_EXISTS)
    (map-set friends friend true)
    (ok "Friend added successfully")
  )
)

(define-public (remove-friend (friend principal))
  (begin
    (asserts! (is-some (map-get? friends friend)) ERR_NOT_FOUND)
    (map-delete friends friend)
    (ok "Friend removed successfully")
  )
)

(define-public (post-achievement 
    (title (string-ascii 200))
    (description (string-ascii 500))
    (achievement-type (string-ascii 50))
    (impact-score uint)
  )
  (let (
    (achievement-id (var-get next-achievement-id))
    (fomo-score (calculate-fomo-impact tx-sender achievement-type impact-score))
  )
    (asserts! (var-get system-active) ERR_NOT_AUTHORIZED)
    (asserts! (validate-achievement-data title description impact-score) ERR_INVALID_PARAMETERS)
    
    ;; Create achievement record
    (map-set achievements
      { user: tx-sender, achievement-id: achievement-id }
      {
        title: title,
        description: description,
        achievement-type: achievement-type,
        impact-score: impact-score,
        timestamp: stacks-block-height,
        verified: false,
        notification-count: u0
      }
    )
    
    ;; Update user statistics
    (update-user-stats tx-sender achievement-type impact-score)
    
    ;; Send notifications to friends
    (send-notification-to-friends achievement-id tx-sender fomo-score)
    
    ;; Update counters
    (var-set next-achievement-id (+ achievement-id u1))
    (var-set total-achievements (+ (var-get total-achievements) u1))
    
    (ok achievement-id)
  )
)

(define-public (verify-achievement (user principal) (achievement-id uint))
  (let (
    (achievement-key { user: user, achievement-id: achievement-id })
    (achievement-data (unwrap! (map-get? achievements achievement-key) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (not (get verified achievement-data)) ERR_ALREADY_EXISTS)
    
    (map-set achievements achievement-key
      (merge achievement-data { verified: true })
    )
    
    (ok "Achievement verified successfully")
  )
)

(define-public (react-to-notification (achievement-id uint) (user principal) (reaction (string-ascii 20)))
  (let (
    (notification-key { achievement-id: achievement-id, notified-user: tx-sender })
    (notification-data (unwrap! (map-get? achievement-notifications notification-key) ERR_NOT_FOUND))
  )
    (map-set achievement-notifications notification-key
      (merge notification-data 
        {
          viewed: true,
          reaction: reaction,
          fomo-level: (+ (get fomo-level notification-data) u1)
        }
      )
    )
    
    (ok "Reaction recorded successfully")
  )
)

(define-public (update-notification-settings 
    (enable-promotions bool)
    (enable-vacations bool)
    (enable-milestones bool)
    (enable-purchases bool)
    (notification-frequency uint)
    (fomo-threshold uint)
  )
  (begin
    (asserts! (<= notification-frequency u10) ERR_INVALID_PARAMETERS)
    (asserts! (<= fomo-threshold u100) ERR_INVALID_PARAMETERS)
    
    (map-set notification-settings tx-sender
      {
        enable-promotions: enable-promotions,
        enable-vacations: enable-vacations,
        enable-milestones: enable-milestones,
        enable-purchases: enable-purchases,
        notification-frequency: notification-frequency,
        fomo-threshold: fomo-threshold
      }
    )
    
    (ok "Notification settings updated")
  )
)

(define-public (compare-with-friend (friend principal))
  (let (
    (user-stats-data (default-to
      { total-achievements: u0, total-impact-score: u0, notifications-sent: u0,
        notifications-received: u0, last-achievement-date: u0, reputation-score: u0 }
      (map-get? user-stats tx-sender)
    ))
    (friend-stats-data (default-to
      { total-achievements: u0, total-impact-score: u0, notifications-sent: u0,
        notifications-received: u0, last-achievement-date: u0, reputation-score: u0 }
      (map-get? user-stats friend)
    ))
    (achievement-gap (if (> (get total-achievements friend-stats-data) (get total-achievements user-stats-data))
                      (- (get total-achievements friend-stats-data) (get total-achievements user-stats-data))
                      u0
                    ))
    (comparison-score (if (> achievement-gap u0) (* achievement-gap u10) u0))
  )
    (asserts! (is-some (map-get? friends friend)) ERR_NOT_FOUND)
    
    (map-set social-comparison
      { user1: tx-sender, user2: friend }
      {
        comparison-score: comparison-score,
        last-updated: stacks-block-height,
        achievement-gap: achievement-gap,
        mutual-friend: true
      }
    )
    
    (ok {
      your-achievements: (get total-achievements user-stats-data),
      friend-achievements: (get total-achievements friend-stats-data),
      achievement-gap: achievement-gap,
      fomo-score: comparison-score
    })
  )
)

;; read only functions
(define-read-only (get-achievement (user principal) (achievement-id uint))
  (map-get? achievements { user: user, achievement-id: achievement-id })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-notification-settings (user principal))
  (map-get? notification-settings user)
)

(define-read-only (get-social-comparison (user1 principal) (user2 principal))
  (map-get? social-comparison { user1: user1, user2: user2 })
)

(define-read-only (is-friend (friend principal))
  (default-to false (map-get? friends friend))
)

(define-read-only (get-contract-stats)
  {
    total-users: (var-get total-users),
    total-achievements: (var-get total-achievements),
    next-achievement-id: (var-get next-achievement-id),
    contract-balance: (var-get contract-balance),
    system-active: (var-get system-active)
  }
)

;; private functions
(define-private (calculate-fomo-impact (user principal) (achievement-type (string-ascii 50)) (impact-score uint))
  (let (
    (user-stats-data (default-to
      { total-achievements: u0, total-impact-score: u0, notifications-sent: u0,
        notifications-received: u0, last-achievement-date: u0, reputation-score: u0 }
      (map-get? user-stats user)
    ))
    (base-fomo-score (* impact-score u2))
  )
    (if (is-eq achievement-type "promotion")
      (+ base-fomo-score u20)
      (if (is-eq achievement-type "vacation")
        (+ base-fomo-score u15)
        (if (is-eq achievement-type "purchase")
          (+ base-fomo-score u10)
          base-fomo-score
        )
      )
    )
  )
)

(define-private (update-user-stats (user principal) (achievement-type (string-ascii 50)) (impact-score uint))
  (let (
    (current-stats (default-to
      { total-achievements: u0, total-impact-score: u0, notifications-sent: u0,
        notifications-received: u0, last-achievement-date: u0, reputation-score: u0 }
      (map-get? user-stats user)
    ))
    (new-total-achievements (+ (get total-achievements current-stats) u1))
    (new-total-impact (+ (get total-impact-score current-stats) impact-score))
    (new-reputation (+ (get reputation-score current-stats) (/ impact-score u5)))
  )
    (map-set user-stats user
      {
        total-achievements: new-total-achievements,
        total-impact-score: new-total-impact,
        notifications-sent: (get notifications-sent current-stats),
        notifications-received: (get notifications-received current-stats),
        last-achievement-date: stacks-block-height,
        reputation-score: new-reputation
      }
    )
  )
)

(define-private (send-notification-to-friends (achievement-id uint) (user principal) (fomo-score uint))
  (let (
    (notification-cost (* NOTIFICATION_FEE (get-friend-count user)))
  )
    (if (>= (var-get contract-balance) notification-cost)
      (begin
        (var-set contract-balance (- (var-get contract-balance) notification-cost))
        true
      )
      false
    )
  )
)

(define-private (get-friend-count (user principal))
  ;; Simplified friend count calculation
  u5 ;; Returns a default of 5 friends for demonstration
)

(define-private (validate-achievement-data (title (string-ascii 200)) (description (string-ascii 500)) (impact-score uint))
  (and
    (> (len title) u0)
    (<= (len title) MAX_ACHIEVEMENT_LENGTH)
    (<= (len description) MAX_DESCRIPTION_LENGTH)
    (>= impact-score MIN_IMPACT_SCORE)
    (<= impact-score MAX_IMPACT_SCORE)
  )
)

