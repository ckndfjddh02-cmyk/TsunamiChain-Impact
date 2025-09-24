;; Tsunami Resilience Rewards Smart Contract
;; Manages token incentives for early warning participation, coastal restoration, and community preparedness

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-insufficient-balance (err u401))
(define-constant err-invalid-amount (err u402))
(define-constant err-user-not-found (err u403))
(define-constant err-activity-not-found (err u404))
(define-constant err-already-claimed (err u405))
(define-constant err-invalid-multiplier (err u406))

;; Token configuration
(define-constant token-name "TsunamiResilience")
(define-constant token-symbol "TSR")
(define-constant token-decimals u6)
(define-constant max-supply u1000000000000) ;; 1 million tokens with 6 decimals

;; Reward amounts (in microTokens)
(define-constant warning-participation-reward u100000) ;; 0.1 TSR
(define-constant restoration-base-reward u500000) ;; 0.5 TSR
(define-constant preparedness-training-reward u200000) ;; 0.2 TSR
(define-constant data-contribution-reward u50000) ;; 0.05 TSR
(define-constant verification-reward u25000) ;; 0.025 TSR

;; Data Variables
(define-data-var total-supply uint u0)
(define-data-var next-activity-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var reward-pool uint u0)
(define-data-var community-multiplier uint u100) ;; 100% base multiplier

;; Data Maps
(define-map token-balances principal uint)
(define-map token-allowances { owner: principal, spender: principal } uint)

(define-map user-profiles
  { user: principal }
  {
    reputation-score: uint,
    total-earnings: uint,
    activities-completed: uint,
    warning-participations: uint,
    restoration-hours: uint,
    data-contributions: uint,
    verification-count: uint,
    join-date: uint,
    community-level: (string-ascii 20)
  }
)

(define-map reward-activities
  { activity-id: uint }
  {
    activity-type: (string-ascii 30), ;; "warning", "restoration", "training", "data", "verification"
    description: (string-ascii 100),
    base-reward: uint,
    multiplier: uint,
    requirements: (string-ascii 150),
    duration-hours: uint,
    participants-limit: uint,
    current-participants: uint,
    created-by: principal,
    creation-date: uint,
    deadline: uint,
    status: (string-ascii 20) ;; "active", "completed", "expired"
  }
)

(define-map reward-claims
  { claim-id: uint }
  {
    claimer: principal,
    activity-id: uint,
    reward-amount: uint,
    claim-date: uint,
    verification-required: bool,
    verified: bool,
    verifier: (optional principal),
    evidence-hash: (string-ascii 64),
    status: (string-ascii 20) ;; "pending", "approved", "rejected"
  }
)

(define-map community-achievements
  { user: principal, achievement-type: (string-ascii 50) }
  {
    earned-date: uint,
    reward-bonus: uint,
    criteria-met: (string-ascii 100)
  }
)

(define-map restoration-projects
  { project-id: uint }
  {
    project-name: (string-ascii 80),
    location: (string-ascii 60),
    project-lead: principal,
    total-reward-pool: uint,
    hours-contributed: uint,
    participants: uint,
    completion-percentage: uint,
    start-date: uint,
    target-completion: uint
  }
)

;; Public Functions

;; Initialize reward pool (owner only)
(define-public (initialize-reward-pool (initial-amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> initial-amount u0) err-invalid-amount)
    
    (var-set total-supply (+ (var-get total-supply) initial-amount))
    (var-set reward-pool (+ (var-get reward-pool) initial-amount))
    (map-set token-balances contract-owner (+ (default-to u0 (map-get? token-balances contract-owner)) initial-amount))
    
    (ok initial-amount)
  )
)

;; Create user profile
(define-public (create-user-profile)
  (let
    (
      (existing-profile (map-get? user-profiles { user: tx-sender }))
    )
    (asserts! (is-none existing-profile) err-already-claimed)
    
    (map-set user-profiles
      { user: tx-sender }
      {
        reputation-score: u100, ;; Starting reputation
        total-earnings: u0,
        activities-completed: u0,
        warning-participations: u0,
        restoration-hours: u0,
        data-contributions: u0,
        verification-count: u0,
        join-date: stacks-block-height,
        community-level: "newcomer"
      }
    )
    
    (ok true)
  )
)

;; Create reward activity
(define-public (create-reward-activity (activity-type (string-ascii 30)) (description (string-ascii 100)) (base-reward uint) (multiplier uint) (requirements (string-ascii 150)) (duration-hours uint) (participants-limit uint) (deadline uint))
  (let
    (
      (activity-id (var-get next-activity-id))
    )
    (asserts! (> base-reward u0) err-invalid-amount)
    (asserts! (and (>= multiplier u50) (<= multiplier u500)) err-invalid-multiplier) ;; 50% to 500%
    
    (map-set reward-activities
      { activity-id: activity-id }
      {
        activity-type: activity-type,
        description: description,
        base-reward: base-reward,
        multiplier: multiplier,
        requirements: requirements,
        duration-hours: duration-hours,
        participants-limit: participants-limit,
        current-participants: u0,
        created-by: tx-sender,
        creation-date: stacks-block-height,
        deadline: deadline,
        status: "active"
      }
    )
    
    (var-set next-activity-id (+ activity-id u1))
    (ok activity-id)
  )
)

;; Claim reward for activity participation
(define-public (claim-activity-reward (activity-id uint) (evidence-hash (string-ascii 64)))
  (let
    (
      (claim-id (var-get next-claim-id))
      (activity (unwrap! (map-get? reward-activities { activity-id: activity-id }) err-activity-not-found))
      (user-profile (unwrap! (map-get? user-profiles { user: tx-sender }) err-user-not-found))
      (calculated-reward (/ (* (get base-reward activity) (get multiplier activity)) u100))
    )
    (asserts! (is-eq (get status activity) "active") err-activity-not-found)
    (asserts! (< (get current-participants activity) (get participants-limit activity)) err-invalid-amount)
    
    (map-set reward-claims
      { claim-id: claim-id }
      {
        claimer: tx-sender,
        activity-id: activity-id,
        reward-amount: calculated-reward,
        claim-date: stacks-block-height,
        verification-required: (> calculated-reward u100000), ;; Require verification for rewards > 0.1 TSR
        verified: false,
        verifier: none,
        evidence-hash: evidence-hash,
        status: "pending"
      }
    )
    
    ;; Update activity participation count
    (map-set reward-activities
      { activity-id: activity-id }
      (merge activity { current-participants: (+ (get current-participants activity) u1) })
    )
    
    (var-set next-claim-id (+ claim-id u1))
    (ok claim-id)
  )
)

;; Verify and approve reward claim
(define-public (verify-reward-claim (claim-id uint) (approved bool))
  (let
    (
      (claim (unwrap! (map-get? reward-claims { claim-id: claim-id }) err-activity-not-found))
      (user-profile (unwrap! (map-get? user-profiles { user: (get claimer claim) }) err-user-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status claim) "pending") err-already-claimed)
    
    (if approved
        (begin
          ;; Distribute reward
          (try! (distribute-tokens (get claimer claim) (get reward-amount claim)))
          
          ;; Update user profile
          (map-set user-profiles
            { user: (get claimer claim) }
            (merge user-profile {
              total-earnings: (+ (get total-earnings user-profile) (get reward-amount claim)),
              activities-completed: (+ (get activities-completed user-profile) u1),
              reputation-score: (+ (get reputation-score user-profile) u10)
            })
          )
          
          ;; Update claim status
          (map-set reward-claims
            { claim-id: claim-id }
            (merge claim {
              verified: true,
              verifier: (some tx-sender),
              status: "approved"
            })
          )
        )
        ;; Reject claim
        (map-set reward-claims
          { claim-id: claim-id }
          (merge claim { status: "rejected" })
        )
    )
    
    (ok approved)
  )
)

;; Distribute early warning participation rewards
(define-public (distribute-warning-reward (participants (list 10 principal)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (fold distribute-warning-to-user participants (ok u0))
  )
)

;; Record coastal restoration participation
(define-public (record-restoration-hours (project-id uint) (hours-contributed uint))
  (let
    (
      (user-profile (unwrap! (map-get? user-profiles { user: tx-sender }) err-user-not-found))
      (restoration-reward (/ (* restoration-base-reward hours-contributed) u1)) ;; Base reward per hour
    )
    (asserts! (> hours-contributed u0) err-invalid-amount)
    
    ;; Update user profile
    (map-set user-profiles
      { user: tx-sender }
      (merge user-profile {
        restoration-hours: (+ (get restoration-hours user-profile) hours-contributed)
      })
    )
    
    ;; Distribute reward
    (try! (distribute-tokens tx-sender restoration-reward))
    
    (ok hours-contributed)
  )
)

;; Record data contribution
(define-public (record-data-contribution (data-type (string-ascii 30)) (quality-score uint))
  (let
    (
      (user-profile (unwrap! (map-get? user-profiles { user: tx-sender }) err-user-not-found))
      (quality-multiplier (if (<= quality-score u3) u50 (if (<= quality-score u7) u100 u150)))
      (contribution-reward (/ (* data-contribution-reward quality-multiplier) u100))
    )
    (asserts! (and (>= quality-score u1) (<= quality-score u10)) err-invalid-amount)
    
    ;; Update user profile
    (map-set user-profiles
      { user: tx-sender }
      (merge user-profile {
        data-contributions: (+ (get data-contributions user-profile) u1),
        reputation-score: (+ (get reputation-score user-profile) quality-score)
      })
    )
    
    ;; Distribute reward
    (try! (distribute-tokens tx-sender contribution-reward))
    
    (ok contribution-reward)
  )
)

;; Update community multiplier
(define-public (update-community-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (>= new-multiplier u50) (<= new-multiplier u300)) err-invalid-multiplier)
    
    (var-set community-multiplier new-multiplier)
    (ok new-multiplier)
  )
)

;; Private Functions

;; Distribute tokens to user
(define-private (distribute-tokens (recipient principal) (amount uint))
  (let
    (
      (current-balance (default-to u0 (map-get? token-balances recipient)))
      (contract-balance (default-to u0 (map-get? token-balances contract-owner)))
    )
    (asserts! (>= contract-balance amount) err-insufficient-balance)
    
    ;; Update balances
    (map-set token-balances contract-owner (- contract-balance amount))
    (map-set token-balances recipient (+ current-balance amount))
    
    (ok amount)
  )
)

;; Distribute warning reward to individual user
(define-private (distribute-warning-to-user (user principal) (previous-result (response uint uint)))
  (let
    (
      (user-profile-opt (map-get? user-profiles { user: user }))
    )
    (match user-profile-opt
      user-profile
      (begin
        ;; Update user profile
        (map-set user-profiles
          { user: user }
          (merge user-profile {
            warning-participations: (+ (get warning-participations user-profile) u1),
            reputation-score: (+ (get reputation-score user-profile) u5)
          })
        )
        
        ;; Distribute reward
        (distribute-tokens user warning-participation-reward)
      )
      (ok u0) ;; Skip if user profile doesn't exist
    )
  )
)

;; Read-only functions

;; Get token balance
(define-read-only (get-balance (user principal))
  (default-to u0 (map-get? token-balances user))
)

;; Get user profile
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

;; Get reward activity
(define-read-only (get-reward-activity (activity-id uint))
  (map-get? reward-activities { activity-id: activity-id })
)

;; Get reward claim
(define-read-only (get-reward-claim (claim-id uint))
  (map-get? reward-claims { claim-id: claim-id })
)

;; Get total supply
(define-read-only (get-total-supply)
  (var-get total-supply)
)

;; Get current reward pool
(define-read-only (get-reward-pool)
  (var-get reward-pool)
)

;; Get community multiplier
(define-read-only (get-community-multiplier)
  (var-get community-multiplier)
)

;; Calculate potential reward
(define-read-only (calculate-reward (base-reward uint) (multiplier uint) (community-bonus uint))
  (/ (* base-reward (* multiplier (+ u100 community-bonus))) u10000)
)

;; Get user reputation level
(define-read-only (get-reputation-level (reputation-score uint))
  (if (< reputation-score u100)
      "newcomer"
      (if (< reputation-score u300)
          "contributor"
          (if (< reputation-score u600)
              "advocate"
              (if (< reputation-score u1000)
                  "guardian"
                  "champion"))))
)

;; Check user eligibility for activity
(define-read-only (is-eligible-for-activity (user principal) (activity-id uint))
  (match (map-get? user-profiles { user: user })
    profile
    (match (map-get? reward-activities { activity-id: activity-id })
      activity
      (and
        (is-eq (get status activity) "active")
        (< (get current-participants activity) (get participants-limit activity))
        (>= (get reputation-score profile) u50) ;; Minimum reputation required
      )
      false
    )
    false
  )
)

;; title: tsunami-resilience-rewards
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

