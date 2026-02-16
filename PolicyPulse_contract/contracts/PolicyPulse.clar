;; PolicyPulse - Regulatory Impact and Policy Shift Tracking Synthetic Derivatives
;; This contract enables tracking of regulatory policies and creation of synthetic derivatives
;; based on predicted policy outcomes and impacts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-policy-not-active (err u106))
(define-constant err-position-exists (err u107))

;; Data Variables
(define-data-var policy-nonce uint u0)
(define-data-var derivative-nonce uint u0)
(define-data-var platform-fee-percentage uint u100) ;; 1% = 100 basis points

;; Policy Status
(define-constant STATUS-PROPOSED u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-IMPLEMENTED u3)
(define-constant STATUS-REJECTED u4)

;; Data Maps

;; Stores regulatory policy information
(define-map policies
    { policy-id: uint }
    {
        title: (string-ascii 256),
        description: (string-ascii 1024),
        category: (string-ascii 64),
        status: uint,
        impact-score: int,
        created-at: uint,
        created-by: principal,
        settlement-date: uint,
        final-outcome: (optional bool)
    }
)

;; Stores synthetic derivative contracts based on policies
(define-map derivatives
    { derivative-id: uint }
    {
        policy-id: uint,
        name: (string-ascii 128),
        strike-impact: int,
        premium: uint,
        total-volume: uint,
        created-at: uint,
        expiry-block: uint,
        is-settled: bool
    }
)

;; Tracks user positions on derivatives
(define-map positions
    { user: principal, derivative-id: uint }
    {
        position-type: bool, ;; true = long (positive impact), false = short (negative impact)
        amount: uint,
        entry-impact: int,
        entry-block: uint
    }
)

;; Tracks user balances for collateral
(define-map user-balances
    { user: principal }
    { balance: uint }
)

;; Policy impact votes for decentralized scoring
(define-map policy-votes
    { policy-id: uint, voter: principal }
    { impact-vote: int, voted-at: uint }
)

;; Aggregated vote data per policy
(define-map policy-vote-stats
    { policy-id: uint }
    { total-votes: uint, cumulative-impact: int }
)

;; Public Functions

;; Create a new regulatory policy
(define-public (create-policy
    (title (string-ascii 256))
    (description (string-ascii 1024))
    (category (string-ascii 64))
    (settlement-date uint))
    (let
        (
            (policy-id (+ (var-get policy-nonce) u1))
        )
        (asserts! (> (len title) u0) err-invalid-params)
        (asserts! (> settlement-date stacks-block-height) err-invalid-params)

        (map-set policies
            { policy-id: policy-id }
            {
                title: title,
                description: description,
                category: category,
                status: STATUS-PROPOSED,
                impact-score: 0,
                created-at: stacks-block-height,
                created-by: tx-sender,
                settlement-date: settlement-date,
                final-outcome: none
            }
        )
        (var-set policy-nonce policy-id)
        (ok policy-id)
    )
)

;; Update policy status (owner or creator only)
(define-public (update-policy-status (policy-id uint) (new-status uint))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner)
                     (is-eq tx-sender (get created-by policy))) err-unauthorized)
        (asserts! (<= new-status STATUS-REJECTED) err-invalid-params)

        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: new-status })
        )
        (ok true)
    )
)

;; Vote on policy impact (used for decentralized impact scoring)
(define-public (vote-policy-impact (policy-id uint) (impact-vote int))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
            (existing-vote (map-get? policy-votes { policy-id: policy-id, voter: tx-sender }))
            (stats (default-to
                { total-votes: u0, cumulative-impact: 0 }
                (map-get? policy-vote-stats { policy-id: policy-id })))
        )
        (asserts! (is-none existing-vote) err-already-exists)
        (asserts! (and (>= impact-vote -100) (<= impact-vote 100)) err-invalid-params)

        ;; Record vote
        (map-set policy-votes
            { policy-id: policy-id, voter: tx-sender }
            { impact-vote: impact-vote, voted-at: stacks-block-height }
        )

        ;; Update stats
        (map-set policy-vote-stats
            { policy-id: policy-id }
            {
                total-votes: (+ (get total-votes stats) u1),
                cumulative-impact: (+ (get cumulative-impact stats) impact-vote)
            }
        )

        ;; Update policy impact score (average)
        (let
            (
                (new-stats (unwrap-panic (map-get? policy-vote-stats { policy-id: policy-id })))
                (avg-impact (/ (get cumulative-impact new-stats) (to-int (get total-votes new-stats))))
            )
            (map-set policies
                { policy-id: policy-id }
                (merge policy { impact-score: avg-impact })
            )
        )

        (ok true)
    )
)

;; Create a synthetic derivative based on a policy
(define-public (create-derivative
    (policy-id uint)
    (name (string-ascii 128))
    (strike-impact int)
    (premium uint)
    (expiry-block uint))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
            (derivative-id (+ (var-get derivative-nonce) u1))
        )
        (asserts! (is-eq (get status policy) STATUS-ACTIVE) err-policy-not-active)
        (asserts! (> expiry-block stacks-block-height) err-invalid-params)
        (asserts! (> premium u0) err-invalid-params)

        (map-set derivatives
            { derivative-id: derivative-id }
            {
                policy-id: policy-id,
                name: name,
                strike-impact: strike-impact,
                premium: premium,
                total-volume: u0,
                created-at: stacks-block-height,
                expiry-block: expiry-block,
                is-settled: false
            }
        )
        (var-set derivative-nonce derivative-id)
        (ok derivative-id)
    )
)

;; Deposit collateral
(define-public (deposit (amount uint))
    (let
        (
            (current-balance (default-to { balance: u0 }
                (map-get? user-balances { user: tx-sender })))
        )
        (asserts! (> amount u0) err-invalid-params)

        (map-set user-balances
            { user: tx-sender }
            { balance: (+ (get balance current-balance) amount) }
        )
        (ok true)
    )
)

;; Withdraw collateral
(define-public (withdraw (amount uint))
    (let
        (
            (current-balance (unwrap! (map-get? user-balances { user: tx-sender })
                err-insufficient-balance))
        )
        (asserts! (>= (get balance current-balance) amount) err-insufficient-balance)

        (map-set user-balances
            { user: tx-sender }
            { balance: (- (get balance current-balance) amount) }
        )
        (ok true)
    )
)

;; Open a position on a derivative
(define-public (open-position
    (derivative-id uint)
    (position-type bool)
    (amount uint))
    (let
        (
            (derivative (unwrap! (map-get? derivatives { derivative-id: derivative-id })
                err-not-found))
            (policy (unwrap! (map-get? policies { policy-id: (get policy-id derivative) })
                err-not-found))
            (user-balance (unwrap! (map-get? user-balances { user: tx-sender })
                err-insufficient-balance))
            (existing-position (map-get? positions
                { user: tx-sender, derivative-id: derivative-id }))
            (required-collateral (+ amount (get premium derivative)))
        )
        (asserts! (is-none existing-position) err-position-exists)
        (asserts! (not (get is-settled derivative)) err-invalid-params)
        (asserts! (< stacks-block-height (get expiry-block derivative)) err-invalid-params)
        (asserts! (>= (get balance user-balance) required-collateral) err-insufficient-balance)

        ;; Deduct collateral
        (map-set user-balances
            { user: tx-sender }
            { balance: (- (get balance user-balance) required-collateral) }
        )

        ;; Create position
        (map-set positions
            { user: tx-sender, derivative-id: derivative-id }
            {
                position-type: position-type,
                amount: amount,
                entry-impact: (get impact-score policy),
                entry-block: stacks-block-height
            }
        )

        ;; Update derivative volume
        (map-set derivatives
            { derivative-id: derivative-id }
            (merge derivative { total-volume: (+ (get total-volume derivative) amount) })
        )

        (ok true)
    )
)

;; Close a position and calculate payout
(define-public (close-position (derivative-id uint))
    (let
        (
            (position (unwrap! (map-get? positions
                { user: tx-sender, derivative-id: derivative-id }) err-not-found))
            (derivative (unwrap! (map-get? derivatives { derivative-id: derivative-id })
                err-not-found))
            (policy (unwrap! (map-get? policies { policy-id: (get policy-id derivative) })
                err-not-found))
            (user-balance (default-to { balance: u0 }
                (map-get? user-balances { user: tx-sender })))
            (current-impact (get impact-score policy))
            (entry-impact (get entry-impact position))
            (impact-diff (- current-impact entry-impact))
            (base-return (get amount position))
            (payout (calculate-payout
                base-return
                impact-diff
                (get position-type position)))
        )
        ;; Return collateral plus payout
        (map-set user-balances
            { user: tx-sender }
            { balance: (+ (get balance user-balance) payout) }
        )

        ;; Remove position
        (map-delete positions { user: tx-sender, derivative-id: derivative-id })

        (ok payout)
    )
)

;; Settle a derivative (can be called after expiry)
(define-public (settle-derivative (derivative-id uint) (final-outcome bool))
    (let
        (
            (derivative (unwrap! (map-get? derivatives { derivative-id: derivative-id })
                err-not-found))
            (policy (unwrap! (map-get? policies { policy-id: (get policy-id derivative) })
                err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (>= stacks-block-height (get expiry-block derivative)) err-invalid-params)
        (asserts! (not (get is-settled derivative)) err-already-exists)

        ;; Mark derivative as settled
        (map-set derivatives
            { derivative-id: derivative-id }
            (merge derivative { is-settled: true })
        )

        ;; Update policy final outcome
        (map-set policies
            { policy-id: (get policy-id derivative) }
            (merge policy { final-outcome: (some final-outcome) })
        )

        (ok true)
    )
)

;; Read-only functions

;; Get policy details
(define-read-only (get-policy (policy-id uint))
    (ok (map-get? policies { policy-id: policy-id }))
)

;; Get derivative details
(define-read-only (get-derivative (derivative-id uint))
    (ok (map-get? derivatives { derivative-id: derivative-id }))
)

;; Get user position
(define-read-only (get-position (user principal) (derivative-id uint))
    (ok (map-get? positions { user: user, derivative-id: derivative-id }))
)

;; Get user balance
(define-read-only (get-balance (user principal))
    (ok (get balance (default-to { balance: u0 }
        (map-get? user-balances { user: user }))))
)

;; Get policy vote stats
(define-read-only (get-vote-stats (policy-id uint))
    (ok (map-get? policy-vote-stats { policy-id: policy-id }))
)

;; Get current policy nonce
(define-read-only (get-policy-nonce)
    (ok (var-get policy-nonce))
)

;; Get current derivative nonce
(define-read-only (get-derivative-nonce)
    (ok (var-get derivative-nonce))
)

;; Private functions

;; Calculate payout based on impact difference and position type
(define-private (calculate-payout (base-amount uint) (impact-diff int) (is-long bool))
    (let
        (
            (multiplier (if (and is-long (> impact-diff 0))
                ;; Long position with positive impact
                (+ u100 (to-uint impact-diff))
                (if (and (not is-long) (< impact-diff 0))
                    ;; Short position with negative impact
                    (+ u100 (to-uint (- 0 impact-diff)))
                    ;; Wrong direction or no change
                    u100
                )
            ))
        )
        (/ (* base-amount multiplier) u100)
    )
)
