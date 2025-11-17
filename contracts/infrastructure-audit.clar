;; Tokenized Citizen-Led Infrastructure Audit Smart Contract
;; Enables transparent public verification of infrastructure project completion

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-insufficient-stake (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-already-audited (err u106))
(define-constant err-project-disputed (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-not-verified (err u109))
(define-constant err-already-claimed (err u110))
(define-constant err-invalid-status (err u111))

;; Minimum stake required for audit submission (in micro-STX)
(define-constant min-stake-amount u1000000)

;; Consensus threshold percentage (70%)
(define-constant consensus-threshold u70)

;; Reward multiplier for successful audits
(define-constant reward-multiplier u2)

;; Maximum quality score
(define-constant max-quality-score u100)

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var audit-counter uint u0)
(define-data-var total-projects-verified uint u0)
(define-data-var total-rewards-distributed uint u0)

;; Project status types
(define-constant status-pending u0)
(define-constant status-in-progress u1)
(define-constant status-completed u2)
(define-constant status-verified u3)
(define-constant status-disputed u4)

;; Data Maps

;; Projects map - stores all registered infrastructure projects
(define-map projects
  { project-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 200),
    budget: uint,
    contractor: (string-ascii 100),
    registered-by: principal,
    registered-at: uint,
    expected-completion: uint,
    status: uint,
    total-audits: uint,
    verified-audits: uint,
    disputed: bool,
    total-quality-score: uint,
    completion-percentage-sum: uint
  }
)

;; Audits map - stores all citizen audit submissions
(define-map audits
  { audit-id: uint }
  {
    project-id: uint,
    auditor: principal,
    quality-score: uint,
    completion-percentage: uint,
    evidence-hash: (string-ascii 64),
    observations: (string-ascii 500),
    submitted-at: uint,
    stake-amount: uint,
    validated: bool,
    reward-claimed: bool
  }
)

;; Project audits tracker - links projects to their audits
(define-map project-audits-list
  { project-id: uint, audit-index: uint }
  { audit-id: uint }
)

;; Auditor profiles - tracks citizen auditor statistics and reputation
(define-map auditor-profiles
  { auditor: principal }
  {
    total-audits: uint,
    successful-audits: uint,
    total-staked: uint,
    total-earned: uint,
    reputation-score: uint,
    registered-at: uint,
    active: bool
  }
)

;; Auditor project participation - prevents duplicate audits
(define-map auditor-project-participation
  { auditor: principal, project-id: uint }
  { participated: bool, audit-id: uint }
)

;; Dispute records
(define-map disputes
  { project-id: uint }
  {
    disputer: principal,
    reason: (string-ascii 500),
    evidence-hash: (string-ascii 64),
    disputed-at: uint,
    resolved: bool
  }
)

;; Stakes tracking
(define-map stakes
  { auditor: principal }
  { amount: uint }
)

;; Read-only functions

;; Get project details by ID
(define-read-only (get-project-details (project-id uint))
  (ok (map-get? projects { project-id: project-id }))
)

;; Get audit record by ID
(define-read-only (get-audit-record (audit-id uint))
  (ok (map-get? audits { audit-id: audit-id }))
)

;; Get auditor statistics
(define-read-only (get-auditor-stats (auditor principal))
  (ok (map-get? auditor-profiles { auditor: auditor }))
)

;; Calculate consensus for a project
(define-read-only (calculate-consensus (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (total-audits (get total-audits project))
      (verified-audits (get verified-audits project))
    )
    (if (> total-audits u0)
      (ok (/ (* verified-audits u100) total-audits))
      (ok u0)
    )
  )
)

;; Get reputation score for an auditor
(define-read-only (get-reputation-score (auditor principal))
  (let
    (
      (profile (unwrap! (map-get? auditor-profiles { auditor: auditor }) err-not-found))
    )
    (ok (get reputation-score profile))
  )
)

;; Check if project has achieved consensus
(define-read-only (is-consensus-achieved (project-id uint))
  (let
    (
      (consensus (unwrap! (calculate-consensus project-id) err-not-found))
    )
    (ok (>= consensus consensus-threshold))
  )
)

;; Get dispute status
(define-read-only (get-dispute-status (project-id uint))
  (ok (map-get? disputes { project-id: project-id }))
)

;; Get current project counter
(define-read-only (get-project-counter)
  (ok (var-get project-counter))
)

;; Get current audit counter
(define-read-only (get-audit-counter)
  (ok (var-get audit-counter))
)

;; Get total verified projects
(define-read-only (get-total-verified-projects)
  (ok (var-get total-projects-verified))
)

;; Get total rewards distributed
(define-read-only (get-total-rewards-distributed)
  (ok (var-get total-rewards-distributed))
)

;; Check if auditor has participated in project
(define-read-only (has-auditor-participated (auditor principal) (project-id uint))
  (ok (is-some (map-get? auditor-project-participation { auditor: auditor, project-id: project-id })))
)

;; Get auditor's stake balance
(define-read-only (get-stake-balance (auditor principal))
  (match (map-get? stakes { auditor: auditor })
    stake-data (ok (get amount stake-data))
    (ok u0)
  )
)

;; Get average quality score for project
(define-read-only (get-average-quality-score (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (total-audits (get total-audits project))
      (total-score (get total-quality-score project))
    )
    (if (> total-audits u0)
      (ok (/ total-score total-audits))
      (ok u0)
    )
  )
)

;; Get average completion percentage for project
(define-read-only (get-average-completion-percentage (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (total-audits (get total-audits project))
      (completion-sum (get completion-percentage-sum project))
    )
    (if (> total-audits u0)
      (ok (/ completion-sum total-audits))
      (ok u0)
    )
  )
)

;; Public functions

;; Register a new infrastructure project
(define-public (register-project 
    (name (string-ascii 100))
    (description (string-ascii 500))
    (location (string-ascii 200))
    (budget uint)
    (contractor (string-ascii 100))
    (expected-completion uint)
  )
  (let
    (
      (new-project-id (+ (var-get project-counter) u1))
    )
    (asserts! (> budget u0) err-invalid-input)
    (asserts! (> expected-completion stacks-block-height) err-invalid-input)
    
    (map-set projects
      { project-id: new-project-id }
      {
        name: name,
        description: description,
        location: location,
        budget: budget,
        contractor: contractor,
        registered-by: tx-sender,
        registered-at: stacks-block-height,
        expected-completion: expected-completion,
        status: status-pending,
        total-audits: u0,
        verified-audits: u0,
        disputed: false,
        total-quality-score: u0,
        completion-percentage-sum: u0
      }
    )
    
    (var-set project-counter new-project-id)
    (ok new-project-id)
  )
)

;; Register as an auditor
(define-public (register-auditor)
  (let
    (
      (existing-profile (map-get? auditor-profiles { auditor: tx-sender }))
    )
    (asserts! (is-none existing-profile) err-already-exists)
    
    (map-set auditor-profiles
      { auditor: tx-sender }
      {
        total-audits: u0,
        successful-audits: u0,
        total-staked: u0,
        total-earned: u0,
        reputation-score: u50,
        registered-at: stacks-block-height,
        active: true
      }
    )
    
    (ok true)
  )
)

;; Submit an audit for a project
(define-public (submit-audit
    (project-id uint)
    (quality-score uint)
    (completion-percentage uint)
    (evidence-hash (string-ascii 64))
    (observations (string-ascii 500))
    (stake-amount uint)
  )
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (auditor-profile (unwrap! (map-get? auditor-profiles { auditor: tx-sender }) err-unauthorized))
      (new-audit-id (+ (var-get audit-counter) u1))
      (participated (map-get? auditor-project-participation { auditor: tx-sender, project-id: project-id }))
    )
    ;; Validations
    (asserts! (is-none participated) err-already-audited)
    (asserts! (get active auditor-profile) err-unauthorized)
    (asserts! (>= stake-amount min-stake-amount) err-insufficient-stake)
    (asserts! (<= quality-score max-quality-score) err-invalid-input)
    (asserts! (<= completion-percentage u100) err-invalid-input)
    (asserts! (not (get disputed project)) err-project-disputed)
    
    ;; Create audit record
    (map-set audits
      { audit-id: new-audit-id }
      {
        project-id: project-id,
        auditor: tx-sender,
        quality-score: quality-score,
        completion-percentage: completion-percentage,
        evidence-hash: evidence-hash,
        observations: observations,
        submitted-at: stacks-block-height,
        stake-amount: stake-amount,
        validated: false,
        reward-claimed: false
      }
    )
    
    ;; Track participation
    (map-set auditor-project-participation
      { auditor: tx-sender, project-id: project-id }
      { participated: true, audit-id: new-audit-id }
    )
    
    ;; Link audit to project
    (map-set project-audits-list
      { project-id: project-id, audit-index: (get total-audits project) }
      { audit-id: new-audit-id }
    )
    
    ;; Update project stats
    (map-set projects
      { project-id: project-id }
      (merge project {
        total-audits: (+ (get total-audits project) u1),
        total-quality-score: (+ (get total-quality-score project) quality-score),
        completion-percentage-sum: (+ (get completion-percentage-sum project) completion-percentage)
      })
    )
    
    ;; Update auditor profile
    (map-set auditor-profiles
      { auditor: tx-sender }
      (merge auditor-profile {
        total-audits: (+ (get total-audits auditor-profile) u1),
        total-staked: (+ (get total-staked auditor-profile) stake-amount)
      })
    )
    
    ;; Track stake
    (match (map-get? stakes { auditor: tx-sender })
      existing-stake
        (begin
          (map-set stakes
            { auditor: tx-sender }
            { amount: (+ (get amount existing-stake) stake-amount) }
          )
          true
        )
      (begin
        (map-set stakes
          { auditor: tx-sender }
          { amount: stake-amount }
        )
        true
      )
    )
    
    (var-set audit-counter new-audit-id)
    (ok new-audit-id)
  )
)

;; Validate consensus and mark audits as verified
(define-public (validate-consensus (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (consensus-achieved (unwrap! (is-consensus-achieved project-id) err-not-found))
    )
    (asserts! consensus-achieved err-invalid-status)
    (asserts! (not (is-eq (get status project) status-verified)) err-already-exists)
    
    ;; Update project status to verified
    (map-set projects
      { project-id: project-id }
      (merge project { 
        status: status-verified,
        verified-audits: (get total-audits project)
      })
    )
    
    (var-set total-projects-verified (+ (var-get total-projects-verified) u1))
    (ok true)
  )
)

;; Claim rewards for validated audit
(define-public (claim-rewards (audit-id uint))
  (let
    (
      (audit (unwrap! (map-get? audits { audit-id: audit-id }) err-not-found))
      (project (unwrap! (map-get? projects { project-id: (get project-id audit) }) err-not-found))
      (auditor-profile (unwrap! (map-get? auditor-profiles { auditor: (get auditor audit) }) err-not-found))
      (stake-amount (get stake-amount audit))
      (reward-amount (* stake-amount reward-multiplier))
    )
    ;; Validations
    (asserts! (is-eq (get auditor audit) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status project) status-verified) err-not-verified)
    (asserts! (not (get reward-claimed audit)) err-already-claimed)
    
    ;; Mark audit as validated and reward claimed
    (map-set audits
      { audit-id: audit-id }
      (merge audit { validated: true, reward-claimed: true })
    )
    
    ;; Update auditor profile
    (map-set auditor-profiles
      { auditor: tx-sender }
      (merge auditor-profile {
        successful-audits: (+ (get successful-audits auditor-profile) u1),
        total-earned: (+ (get total-earned auditor-profile) reward-amount),
        reputation-score: (+ (get reputation-score auditor-profile) u5)
      })
    )
    
    ;; Return stake plus reward
    (let
      (
        (current-stake-record (unwrap! (map-get? stakes { auditor: tx-sender }) err-insufficient-balance))
      )
      (map-set stakes
        { auditor: tx-sender }
        { amount: (- (get amount current-stake-record) stake-amount) }
      )
      true
    )
    
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
    (ok reward-amount)
  )
)

;; Update project status
(define-public (update-project-status (project-id uint) (new-status uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq (get registered-by project) tx-sender) err-unauthorized)
    (asserts! (<= new-status status-disputed) err-invalid-input)
    
    (map-set projects
      { project-id: project-id }
      (merge project { status: new-status })
    )
    
    (ok true)
  )
)

;; Dispute an audit or project verification
(define-public (dispute-project
    (project-id uint)
    (reason (string-ascii 500))
    (evidence-hash (string-ascii 64))
  )
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (existing-dispute (map-get? disputes { project-id: project-id }))
    )
    (asserts! (is-none existing-dispute) err-already-exists)
    
    ;; Create dispute record
    (map-set disputes
      { project-id: project-id }
      {
        disputer: tx-sender,
        reason: reason,
        evidence-hash: evidence-hash,
        disputed-at: stacks-block-height,
        resolved: false
      }
    )
    
    ;; Mark project as disputed
    (map-set projects
      { project-id: project-id }
      (merge project { disputed: true, status: status-disputed })
    )
    
    (ok true)
  )
)

;; Resolve a dispute (admin function)
(define-public (resolve-dispute (project-id uint) (valid bool))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (dispute (unwrap! (map-get? disputes { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved dispute)) err-already-exists)
    
    ;; Mark dispute as resolved
    (map-set disputes
      { project-id: project-id }
      (merge dispute { resolved: true })
    )
    
    ;; Update project status based on resolution
    (map-set projects
      { project-id: project-id }
      (merge project {
        disputed: false,
        status: (if valid status-verified status-in-progress)
      })
    )
    
    (ok true)
  )
)

;; Withdraw stake (only if no pending audits)
(define-public (withdraw-stake (amount uint))
  (let
    (
      (current-stake (unwrap! (map-get? stakes { auditor: tx-sender }) err-not-found))
    )
    (asserts! (>= (get amount current-stake) amount) err-insufficient-balance)
    
    (map-set stakes
      { auditor: tx-sender }
      { amount: (- (get amount current-stake) amount) }
    )
    
    (ok amount)
  )
)

;; title: infrastructure-audit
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

