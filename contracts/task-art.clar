;; TaskArt - Creative Work Bounty Platform
;; A decentralized platform for posting and completing creative bounties on-chain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-task-closed (err u104))
(define-constant err-task-active (err u105))
(define-constant err-already-submitted (err u106))
(define-constant err-invalid-status (err u107))
(define-constant err-deadline-passed (err u108))
(define-constant err-insufficient-funds (err u109))
(define-constant err-transfer-failed (err u110))
(define-constant err-invalid-params (err u111))
(define-constant err-already-approved (err u112))

;; Minimum reward amount (0.1 STX)
(define-constant min-task-reward u100000)

;; Maximum platform fee (5%)
(define-constant max-platform-fee-percent u500)

;; Data Variables
(define-data-var task-id-nonce uint u0)
(define-data-var submission-id-nonce uint u0)
(define-data-var platform-fee-percent uint u250) ;; 2.5%
(define-data-var platform-wallet principal contract-owner)
(define-data-var total-tasks-created uint u0)
(define-data-var total-submissions uint u0)
(define-data-var total-rewards-paid uint u0)

;; Task status
(define-constant status-active u1)
(define-constant status-completed u2)
(define-constant status-cancelled u3)

;; Submission status
(define-constant submission-pending u1)
(define-constant submission-approved u2)
(define-constant submission-rejected u3)

;; Data Maps

;; Task data structure
(define-map tasks
  uint
  {
    creator: principal,
    reward-amount: uint,
    title: (string-utf8 256),
    category: (string-utf8 64),
    deadline: uint,
    status: uint,
    submission-count: uint,
    approved-submission: (optional uint),
    created-at: uint,
    completed-at: (optional uint)
  }
)

;; Submission data structure
(define-map submissions
  uint
  {
    task-id: uint,
    contributor: principal,
    content-hash: (string-utf8 256),
    submitted-at: uint,
    status: uint,
    reviewed-at: (optional uint)
  }
)

;; Track submissions per task
(define-map task-submissions
  { task-id: uint, index: uint }
  uint
)

;; Track user submissions
(define-map user-submissions
  { user: principal, index: uint }
  uint
)

(define-map user-submission-count
  principal
  uint
)

;; Prevent duplicate submissions per user per task
(define-map user-task-submitted
  { user: principal, task-id: uint }
  bool
)

;; User statistics
(define-map user-stats
  principal
  {
    total-submitted: uint,
    total-approved: uint,
    total-earnings: uint
  }
)

;; Private Functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u10000)
)

(define-private (calculate-creator-payout (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (increment-task-nonce)
  (let ((current (var-get task-id-nonce)))
    (var-set task-id-nonce (+ current u1))
    current
  )
)

(define-private (increment-submission-nonce)
  (let ((current (var-get submission-id-nonce)))
    (var-set submission-id-nonce (+ current u1))
    current
  )
)

(define-private (update-user-stats (user principal) (approved bool) (earnings uint))
  (let (
    (current-stats (default-to
      { total-submitted: u0, total-approved: u0, total-earnings: u0 }
      (map-get? user-stats user)
    ))
  )
    (map-set user-stats user {
      total-submitted: (+ (get total-submitted current-stats) u1),
      total-approved: (if approved (+ (get total-approved current-stats) u1) (get total-approved current-stats)),
      total-earnings: (+ (get total-earnings current-stats) earnings)
    })
  )
)

;; Public Functions

;; Create a new task with reward
(define-public (create-task (reward-amount uint) (title (string-utf8 256)) (category (string-utf8 64)) (deadline uint))
  (let (
    (new-task-id (increment-task-nonce))
    (platform-fee (calculate-platform-fee reward-amount))
    (total-amount reward-amount)
  )
    (asserts! (>= reward-amount min-task-reward) err-invalid-amount)
    (asserts! (> deadline stacks-block-height) err-invalid-params)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (> (len category) u0) err-invalid-params)
    
    ;; Transfer reward to contract
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    ;; Store task data
    (map-set tasks new-task-id {
      creator: tx-sender,
      reward-amount: reward-amount,
      title: title,
      category: category,
      deadline: deadline,
      status: status-active,
      submission-count: u0,
      approved-submission: none,
      created-at: stacks-block-height,
      completed-at: none
    })
    
    (var-set total-tasks-created (+ (var-get total-tasks-created) u1))
    (ok new-task-id)
  )
)

;; Submit work to a task
(define-public (submit-work (task-id uint) (content-hash (string-utf8 256)))
  (let (
    (task (unwrap! (map-get? tasks task-id) err-not-found))
    (new-submission-id (increment-submission-nonce))
    (submission-index (get submission-count task))
    (user-sub-count (default-to u0 (map-get? user-submission-count tx-sender)))
  )
    (asserts! (is-eq (get status task) status-active) err-task-closed)
    (asserts! (<= stacks-block-height (get deadline task)) err-deadline-passed)
    (asserts! (is-none (map-get? user-task-submitted { user: tx-sender, task-id: task-id })) err-already-submitted)
    (asserts! (> (len content-hash) u0) err-invalid-params)
    
    ;; Create submission
    (map-set submissions new-submission-id {
      task-id: task-id,
      contributor: tx-sender,
      content-hash: content-hash,
      submitted-at: stacks-block-height,
      status: submission-pending,
      reviewed-at: none
    })
    
    ;; Track submission
    (map-set task-submissions { task-id: task-id, index: submission-index } new-submission-id)
    (map-set user-submissions { user: tx-sender, index: user-sub-count } new-submission-id)
    (map-set user-submission-count tx-sender (+ user-sub-count u1))
    (map-set user-task-submitted { user: tx-sender, task-id: task-id } true)
    
    ;; Update task
    (map-set tasks task-id (merge task { submission-count: (+ submission-index u1) }))
    
    (var-set total-submissions (+ (var-get total-submissions) u1))
    (update-user-stats tx-sender false u0)
    (ok new-submission-id)
  )
)

;; Approve a submission and pay contributor
(define-public (approve-submission (submission-id uint))
  (let (
    (submission (unwrap! (map-get? submissions submission-id) err-not-found))
    (task-id (get task-id submission))
    (task (unwrap! (map-get? tasks task-id) err-not-found))
    (contributor (get contributor submission))
    (reward (get reward-amount task))
    (platform-fee (calculate-platform-fee reward))
    (contributor-payout (- reward platform-fee))
  )
    (asserts! (is-eq tx-sender (get creator task)) err-unauthorized)
    (asserts! (is-eq (get status task) status-active) err-task-closed)
    (asserts! (is-eq (get status submission) submission-pending) err-invalid-status)
    (asserts! (is-none (get approved-submission task)) err-already-approved)
    
    ;; Pay contributor
    (try! (as-contract (stx-transfer? contributor-payout tx-sender contributor)))
    
    ;; Pay platform fee
    (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get platform-wallet))))
    
    ;; Update submission
    (map-set submissions submission-id (merge submission {
      status: submission-approved,
      reviewed-at: (some stacks-block-height)
    }))
    
    ;; Update task
    (map-set tasks task-id (merge task {
      status: status-completed,
      approved-submission: (some submission-id),
      completed-at: (some stacks-block-height)
    }))
    
    (var-set total-rewards-paid (+ (var-get total-rewards-paid) contributor-payout))
    (update-user-stats contributor true contributor-payout)
    (ok true)
  )
)

;; Reject a submission
(define-public (reject-submission (submission-id uint))
  (let (
    (submission (unwrap! (map-get? submissions submission-id) err-not-found))
    (task-id (get task-id submission))
    (task (unwrap! (map-get? tasks task-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator task)) err-unauthorized)
    (asserts! (is-eq (get status submission) submission-pending) err-invalid-status)
    
    (map-set submissions submission-id (merge submission {
      status: submission-rejected,
      reviewed-at: (some stacks-block-height)
    }))
    (ok true)
  )
)

;; Cancel task and refund creator (if no approved submission)
(define-public (cancel-task (task-id uint))
  (let (
    (task (unwrap! (map-get? tasks task-id) err-not-found))
    (reward (get reward-amount task))
  )
    (asserts! (is-eq tx-sender (get creator task)) err-unauthorized)
    (asserts! (is-eq (get status task) status-active) err-task-closed)
    (asserts! (is-none (get approved-submission task)) err-already-approved)
    
    ;; Refund creator
    (try! (as-contract (stx-transfer? reward tx-sender (get creator task))))
    
    ;; Update task
    (map-set tasks task-id (merge task {
      status: status-cancelled,
      completed-at: (some stacks-block-height)
    }))
    (ok true)
  )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee max-platform-fee-percent) err-invalid-amount)
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)

;; Update platform wallet (owner only)
(define-public (update-platform-wallet (new-wallet principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-wallet new-wallet)
    (ok true)
  )
)

;; Read-only Functions

;; Get task details
(define-read-only (get-task (task-id uint))
  (map-get? tasks task-id)
)

;; Get submission details
(define-read-only (get-submission (submission-id uint))
  (map-get? submissions submission-id)
)

;; Get task submission by index
(define-read-only (get-task-submission (task-id uint) (index uint))
  (map-get? task-submissions { task-id: task-id, index: index })
)

;; Get user submission by index
(define-read-only (get-user-submission (user principal) (index uint))
  (map-get? user-submissions { user: user, index: index })
)

;; Check if user submitted to task
(define-read-only (has-user-submitted (user principal) (task-id uint))
  (default-to false (map-get? user-task-submitted { user: user, task-id: task-id }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

;; Get user submission count
(define-read-only (get-user-submission-count (user principal))
  (default-to u0 (map-get? user-submission-count user))
)

;; Get platform fee percentage
(define-read-only (get-platform-fee)
  (var-get platform-fee-percent)
)

;; Get platform wallet
(define-read-only (get-platform-wallet)
  (var-get platform-wallet)
)

;; Get total tasks created
(define-read-only (get-total-tasks)
  (var-get total-tasks-created)
)

;; Get total submissions
(define-read-only (get-total-submissions)
  (var-get total-submissions)
)

;; Get total rewards paid
(define-read-only (get-total-rewards-paid)
  (var-get total-rewards-paid)
)

;; Get current task nonce
(define-read-only (get-task-nonce)
  (var-get task-id-nonce)
)

;; Get current submission nonce
(define-read-only (get-submission-nonce)
  (var-get submission-id-nonce)
)

;; Calculate fee for amount
(define-read-only (calculate-fee (amount uint))
  (calculate-platform-fee amount)
)

;; Get task status
(define-read-only (is-task-active (task-id uint))
  (match (map-get? tasks task-id)
    task (is-eq (get status task) status-active)
    false
  )
)

;; Get submission status
(define-read-only (is-submission-pending (submission-id uint))
  (match (map-get? submissions submission-id)
    submission (is-eq (get status submission) submission-pending)
    false
  )
)

;; title: task-art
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

