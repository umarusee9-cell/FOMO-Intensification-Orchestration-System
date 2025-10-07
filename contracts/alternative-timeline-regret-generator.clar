;; title: alternative-timeline-regret-generator
;; version: 1.0.0
;; summary: Calculates how much better your life would be if you'd made different choices at every decision point
;; description: Advanced decision tracking and alternative outcome calculation system for maximum regret generation

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u501))
(define-constant ERR_INVALID_DECISION (err u502))
(define-constant ERR_ALREADY_EXISTS (err u503))
(define-constant ERR_NOT_FOUND (err u504))
(define-constant ERR_INVALID_PARAMETERS (err u505))
(define-constant ERR_TIMELINE_LOCKED (err u506))
(define-constant MAX_DECISION_LENGTH u300)
(define-constant MAX_OUTCOME_LENGTH u500)
(define-constant MIN_REGRET_SCORE u0)
(define-constant MAX_REGRET_SCORE u1000)
(define-constant DECISION_PROCESSING_FEE u750)
(define-constant REGRET_CALCULATION_REWARD u250)
(define-constant TIMELINE_BRANCHES u5)
(define-constant MAX_LIFE_IMPACT u100)

;; data vars
(define-data-var next-decision-id uint u1)
(define-data-var total-decisions uint u0)
(define-data-var total-regret-score uint u0)
(define-data-var timeline-processing-active bool true)
(define-data-var global-regret-multiplier uint u10)

;; data maps
(define-map life-decisions
  { user: principal, decision-id: uint }
  {
    decision-title: (string-ascii 300),
    decision-description: (string-ascii 500),
    decision-category: (string-ascii 50),
    chosen-path: (string-ascii 100),
    decision-date: uint,
    life-impact-score: uint,
    confidence-level: uint,
    reversible: bool
  }
)

(define-map alternative-outcomes
  { user: principal, decision-id: uint, outcome-id: uint }
  {
    alternative-title: (string-ascii 300),
    outcome-description: (string-ascii 500),
    projected-happiness: uint,
    projected-success: uint,
    projected-wealth: uint,
    projected-relationships: uint,
    probability-score: uint,
    regret-intensity: uint
  }
)

(define-map regret-calculations
  { user: principal, decision-id: uint }
  {
    current-satisfaction: uint,
    best-alternative-score: uint,
    regret-magnitude: uint,
    missed-opportunities: uint,
    what-if-factor: uint,
    timeline-deviation: uint,
    last-calculated: uint
  }
)

(define-map user-regret-profile
  principal
  {
    total-life-regret: uint,
    biggest-regret-category: (string-ascii 50),
    regret-frequency: uint,
    decisions-tracked: uint,
    alternative-scenarios: uint,
    regret-trend: (string-ascii 20),
    mental-impact-score: uint
  }
)

(define-map decision-categories
  (string-ascii 50)
  {
    category-weight: uint,
    average-regret: uint,
    decision-count: uint,
    impact-multiplier: uint
  }
)

(define-map peer-comparison-regret
  { user: principal, peer: principal }
  {
    peer-success-level: uint,
    comparative-regret: uint,
    shared-decision-points: uint,
    regret-differential: uint,
    last-comparison: uint
  }
)

;; public functions
(define-public (record-life-decision
    (decision-title (string-ascii 300))
    (decision-description (string-ascii 500))
    (decision-category (string-ascii 50))
    (chosen-path (string-ascii 100))
    (life-impact-score uint)
    (confidence-level uint)
    (reversible bool)
  )
  (let (
    (decision-id (var-get next-decision-id))
  )
    (asserts! (var-get timeline-processing-active) ERR_NOT_AUTHORIZED)
    (asserts! (validate-decision-data decision-title decision-description life-impact-score confidence-level) ERR_INVALID_PARAMETERS)
    
    ;; Record the life decision
    (map-set life-decisions
      { user: tx-sender, decision-id: decision-id }
      {
        decision-title: decision-title,
        decision-description: decision-description,
        decision-category: decision-category,
        chosen-path: chosen-path,
        decision-date: stacks-block-height,
        life-impact-score: life-impact-score,
        confidence-level: confidence-level,
        reversible: reversible
      }
    )
    
    ;; Update decision tracking
    (update-user-regret-profile tx-sender decision-category)
    (update-category-stats decision-category life-impact-score)
    
    ;; Update counters
    (var-set next-decision-id (+ decision-id u1))
    (var-set total-decisions (+ (var-get total-decisions) u1))
    
    (ok decision-id)
  )
)

(define-public (generate-alternative-outcome
    (decision-id uint)
    (alternative-title (string-ascii 300))
    (outcome-description (string-ascii 500))
    (projected-happiness uint)
    (projected-success uint)
    (projected-wealth uint)
    (projected-relationships uint)
    (probability-score uint)
  )
  (let (
    (outcome-id (get-next-outcome-id tx-sender decision-id))
    (regret-intensity (calculate-regret-intensity projected-happiness projected-success projected-wealth projected-relationships probability-score))
  )
    (asserts! (is-some (map-get? life-decisions { user: tx-sender, decision-id: decision-id })) ERR_NOT_FOUND)
    (asserts! (validate-outcome-data projected-happiness projected-success projected-wealth projected-relationships probability-score) ERR_INVALID_PARAMETERS)
    
    ;; Create alternative outcome
    (map-set alternative-outcomes
      { user: tx-sender, decision-id: decision-id, outcome-id: outcome-id }
      {
        alternative-title: alternative-title,
        outcome-description: outcome-description,
        projected-happiness: projected-happiness,
        projected-success: projected-success,
        projected-wealth: projected-wealth,
        projected-relationships: projected-relationships,
        probability-score: probability-score,
        regret-intensity: regret-intensity
      }
    )
    
    ;; Update regret calculation
    (update-regret-calculation tx-sender decision-id regret-intensity)
    
    (ok outcome-id)
  )
)

(define-public (calculate-life-regret (target-user principal))
  (let (
    (user-profile (get-or-create-regret-profile target-user))
    (total-regret (calculate-total-regret target-user))
    (trend (determine-regret-trend target-user total-regret))
  )
    (map-set user-regret-profile target-user
      (merge user-profile 
        {
          total-life-regret: total-regret,
          regret-trend: trend,
          mental-impact-score: (calculate-mental-impact total-regret)
        }
      )
    )
    
    (var-set total-regret-score (+ (var-get total-regret-score) total-regret))
    
    (ok {
      total-regret: total-regret,
      regret-category: (get biggest-regret-category user-profile),
      mental-impact: (calculate-mental-impact total-regret),
      trend: trend
    })
  )
)

(define-public (compare-regret-with-peer (peer principal))
  (let (
    (user-regret (get total-life-regret (get-or-create-regret-profile tx-sender)))
    (peer-regret (get total-life-regret (get-or-create-regret-profile peer)))
    (regret-differential (if (> peer-regret user-regret) (- peer-regret user-regret) u0))
    (comparative-regret (* regret-differential (var-get global-regret-multiplier)))
  )
    (map-set peer-comparison-regret
      { user: tx-sender, peer: peer }
      {
        peer-success-level: (calculate-peer-success peer),
        comparative-regret: comparative-regret,
        shared-decision-points: (count-shared-decisions tx-sender peer),
        regret-differential: regret-differential,
        last-comparison: stacks-block-height
      }
    )
    
    (ok {
      your-regret: user-regret,
      peer-regret: peer-regret,
      additional-regret: comparative-regret,
      you-could-have-been-better: (> peer-regret user-regret)
    })
  )
)

(define-public (update-decision-outcome
    (decision-id uint)
    (current-satisfaction uint)
    (actual-outcome-description (string-ascii 500))
  )
  (let (
    (decision-key { user: tx-sender, decision-id: decision-id })
    (decision-data (unwrap! (map-get? life-decisions decision-key) ERR_NOT_FOUND))
  )
    (asserts! (<= current-satisfaction u100) ERR_INVALID_PARAMETERS)
    (asserts! (get reversible decision-data) ERR_TIMELINE_LOCKED)
    
    ;; Update satisfaction and recalculate regret
    (update-regret-with-reality tx-sender decision-id current-satisfaction)
    
    (ok "Decision outcome updated and regret recalculated")
  )
)

(define-public (set-regret-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (<= new-multiplier u50) ERR_INVALID_PARAMETERS)
    
    (var-set global-regret-multiplier new-multiplier)
    (ok "Regret multiplier updated")
  )
)

;; read only functions
(define-read-only (get-life-decision (user principal) (decision-id uint))
  (map-get? life-decisions { user: user, decision-id: decision-id })
)

(define-read-only (get-alternative-outcome (user principal) (decision-id uint) (outcome-id uint))
  (map-get? alternative-outcomes { user: user, decision-id: decision-id, outcome-id: outcome-id })
)

(define-read-only (get-regret-calculation (user principal) (decision-id uint))
  (map-get? regret-calculations { user: user, decision-id: decision-id })
)

(define-read-only (get-user-regret-profile (user principal))
  (map-get? user-regret-profile user)
)

(define-read-only (get-peer-comparison (user principal) (peer principal))
  (map-get? peer-comparison-regret { user: user, peer: peer })
)

(define-read-only (get-category-stats (category (string-ascii 50)))
  (map-get? decision-categories category)
)

(define-read-only (get-system-stats)
  {
    total-decisions: (var-get total-decisions),
    total-regret-score: (var-get total-regret-score),
    next-decision-id: (var-get next-decision-id),
    processing-active: (var-get timeline-processing-active),
    regret-multiplier: (var-get global-regret-multiplier)
  }
)

;; private functions
(define-private (validate-decision-data (title (string-ascii 300)) (description (string-ascii 500)) (impact uint) (confidence uint))
  (and
    (> (len title) u0)
    (<= (len title) MAX_DECISION_LENGTH)
    (<= (len description) MAX_OUTCOME_LENGTH)
    (<= impact MAX_LIFE_IMPACT)
    (<= confidence u100)
  )
)

(define-private (validate-outcome-data (happiness uint) (success uint) (wealth uint) (relationships uint) (probability uint))
  (and
    (<= happiness u100)
    (<= success u100)
    (<= wealth u100)
    (<= relationships u100)
    (<= probability u100)
  )
)

(define-private (calculate-regret-intensity (happiness uint) (success uint) (wealth uint) (relationships uint) (probability uint))
  (let (
    (composite-score (+ happiness success wealth relationships))
    (weighted-score (* composite-score probability))
    (regret-base (/ weighted-score u100))
    (calculated-regret (* regret-base (var-get global-regret-multiplier)))
  )
    (if (> calculated-regret MAX_REGRET_SCORE)
      MAX_REGRET_SCORE
      calculated-regret
    )
  )
)
(define-private (update-user-regret-profile (user principal) (category (string-ascii 50)))
  (let (
    (current-profile (get-or-create-regret-profile user))
    (new-decisions (+ (get decisions-tracked current-profile) u1))
  )
    (map-set user-regret-profile user
      (merge current-profile 
        {
          decisions-tracked: new-decisions,
          biggest-regret-category: category,
          regret-frequency: (calculate-regret-frequency user)
        }
      )
    )
  )
)

(define-private (update-category-stats (category (string-ascii 50)) (impact uint))
  (let (
    (current-stats (default-to
      { category-weight: u1, average-regret: u0, decision-count: u0, impact-multiplier: u1 }
      (map-get? decision-categories category)
    ))
    (new-count (+ (get decision-count current-stats) u1))
    (new-weight (+ (get category-weight current-stats) impact))
  )
    (map-set decision-categories category
      {
        category-weight: new-weight,
        average-regret: (/ new-weight new-count),
        decision-count: new-count,
        impact-multiplier: (calculate-impact-multiplier category new-weight)
      }
    )
  )
)

(define-private (update-regret-calculation (user principal) (decision-id uint) (regret-intensity uint))
  (let (
    (current-calc (default-to
      { current-satisfaction: u50, best-alternative-score: u0, regret-magnitude: u0,
        missed-opportunities: u0, what-if-factor: u1, timeline-deviation: u0, last-calculated: u0 }
      (map-get? regret-calculations { user: user, decision-id: decision-id })
    ))
    (new-regret (+ (get regret-magnitude current-calc) regret-intensity))
    (new-opportunities (+ (get missed-opportunities current-calc) u1))
  )
    (map-set regret-calculations
      { user: user, decision-id: decision-id }
      (merge current-calc
        {
          best-alternative-score: regret-intensity,
          regret-magnitude: new-regret,
          missed-opportunities: new-opportunities,
          what-if-factor: (* (get what-if-factor current-calc) u2),
          timeline-deviation: (+ (get timeline-deviation current-calc) u10),
          last-calculated: stacks-block-height
        }
      )
    )
  )
)

(define-private (get-or-create-regret-profile (user principal))
  (default-to
    {
      total-life-regret: u0,
      biggest-regret-category: "unknown",
      regret-frequency: u0,
      decisions-tracked: u0,
      alternative-scenarios: u0,
      regret-trend: "stable",
      mental-impact-score: u0
    }
    (map-get? user-regret-profile user)
  )
)

(define-private (calculate-total-regret (user principal))
  ;; Simplified calculation - in reality would iterate through all user's regret calculations
  (let (
    (profile (get-or-create-regret-profile user))
    (base-regret (* (get decisions-tracked profile) u50))
  )
    (if (> base-regret MAX_REGRET_SCORE)
      MAX_REGRET_SCORE
      base-regret
    )
  )
)
(define-private (determine-regret-trend (user principal) (total-regret uint))
  (if (> total-regret u500)
    "increasing"
    (if (> total-regret u200)
      "stable"
      "decreasing"
    )
  )
)

(define-private (calculate-mental-impact (regret-score uint))
  (/ (* regret-score u80) u100)
)

(define-private (calculate-peer-success (peer principal))
  (let (
    (peer-profile (get-or-create-regret-profile peer))
  )
    (- u100 (/ (get total-life-regret peer-profile) u10))
  )
)

(define-private (count-shared-decisions (user1 principal) (user2 principal))
  ;; Simplified - would normally iterate through decisions
  u3
)

(define-private (calculate-regret-frequency (user principal))
  ;; Simplified calculation
  u5
)

(define-private (calculate-impact-multiplier (category (string-ascii 50)) (weight uint))
  (/ weight u10)
)

(define-private (get-next-outcome-id (user principal) (decision-id uint))
  ;; Simplified - would track outcome IDs per decision
  u1
)

(define-private (update-regret-with-reality (user principal) (decision-id uint) (satisfaction uint))
  (let (
    (calc-key { user: user, decision-id: decision-id })
    (current-calc (unwrap-panic (map-get? regret-calculations calc-key)))
    (reality-gap (if (> u50 satisfaction) (- u50 satisfaction) u0))
    (amplified-regret (* reality-gap u20))
  )
    (map-set regret-calculations calc-key
      (merge current-calc
        {
          current-satisfaction: satisfaction,
          regret-magnitude: (+ (get regret-magnitude current-calc) amplified-regret),
          what-if-factor: (* (get what-if-factor current-calc) u3),
          last-calculated: stacks-block-height
        }
      )
    )
  )
)

