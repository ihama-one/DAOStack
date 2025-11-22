;; title: DAOStack
;; version: 1.0.0
;; summary: Comprehensive DAO governance protocol
;; description: Enables protocol upgrades, treasury fund management, and parameter adjustments through multi-stage voting and timelock execution

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-VOTED (err u102))
(define-constant ERR-VOTING-ENDED (err u103))
(define-constant ERR-VOTING-NOT-ENDED (err u104))
(define-constant ERR-PROPOSAL-FAILED (err u105))
(define-constant ERR-TIMELOCK-NOT-EXPIRED (err u106))
(define-constant ERR-ALREADY-EXECUTED (err u107))
(define-constant ERR-INVALID-PROPOSAL (err u108))
(define-constant ERR-INSUFFICIENT-BALANCE (err u109))
(define-constant ERR-INVALID-PARAMETER (err u110))
(define-constant ERR-PROPOSAL-EXPIRED (err u111))

;; Governance parameters
(define-constant PROPOSAL-DURATION u1440) ;; blocks (~10 days)
(define-constant TIMELOCK-DURATION u144) ;; blocks (~1 day)
(define-constant QUORUM-THRESHOLD u20) ;; 20% of total supply
(define-constant APPROVAL-THRESHOLD u51) ;; 51% of votes cast

;; Proposal types
(define-constant PROPOSAL-TYPE-TREASURY u1)
(define-constant PROPOSAL-TYPE-PARAMETER u2)
(define-constant PROPOSAL-TYPE-UPGRADE u3)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; data vars
;;

(define-data-var proposal-count uint u0)
(define-data-var total-voting-power uint u1000000) ;; Total governance tokens
(define-data-var treasury-balance uint u0)
(define-data-var is-paused bool false)

;; Governance parameters (adjustable)
(define-data-var min-proposal-threshold uint u1000) ;; Min tokens to create proposal
(define-data-var execution-delay uint TIMELOCK-DURATION)
(define-data-var voting-period uint PROPOSAL-DURATION)

;; data maps
;;

;; Voting power per address
(define-map voting-power principal uint)

;; Proposals
(define-map proposals
    uint
    {
        proposer: principal,
        proposal-type: uint,
        title: (string-ascii 100),
        description: (string-ascii 500),
        target: (optional principal),
        amount: uint,
        parameter-name: (string-ascii 50),
        parameter-value: uint,
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        executed: bool,
        execution-block: (optional uint),
        cancelled: bool
    }
)

;; Track votes
(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, power: uint }
)

;; Track if voter has voted
(define-map has-voted
    { proposal-id: uint, voter: principal }
    bool
)

;; Treasury transactions log
(define-map treasury-transactions
    uint
    {
        proposal-id: uint,
        recipient: principal,
        amount: uint,
        executed-at: uint
    }
)

;; public functions
;;

;; Initialize voting power (for testing/setup)
(define-public (set-voting-power (account principal) (power uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (ok (map-set voting-power account power))
    )
)

;; Delegate voting power
(define-public (delegate-voting-power (to principal) (amount uint))
    (let
        (
            (sender-power (default-to u0 (map-get? voting-power tx-sender)))
            (recipient-power (default-to u0 (map-get? voting-power to)))
        )
        (asserts! (>= sender-power amount) ERR-INSUFFICIENT-BALANCE)
        (map-set voting-power tx-sender (- sender-power amount))
        (map-set voting-power to (+ recipient-power amount))
        (ok true)
    )
)

;; Create proposal
(define-public (create-proposal
    (proposal-type uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target (optional principal))
    (amount uint)
    (parameter-name (string-ascii 50))
    (parameter-value uint))
    (let
        (
            (proposer-power (default-to u0 (map-get? voting-power tx-sender)))
            (proposal-id (+ (var-get proposal-count) u1))
            (start-block stacks-block-height)
            (end-block (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= proposer-power (var-get min-proposal-threshold)) ERR-NOT-AUTHORIZED)
        (asserts! (or
            (is-eq proposal-type PROPOSAL-TYPE-TREASURY)
            (is-eq proposal-type PROPOSAL-TYPE-PARAMETER)
            (is-eq proposal-type PROPOSAL-TYPE-UPGRADE)
        ) ERR-INVALID-PROPOSAL)

        ;; Validate proposal type specific requirements
        (asserts! (or
            ;; Treasury proposals need target and amount
            (and (is-eq proposal-type PROPOSAL-TYPE-TREASURY) (is-some target) (> amount u0))
            ;; Parameter proposals need parameter name and value
            (and (is-eq proposal-type PROPOSAL-TYPE-PARAMETER) (> (len parameter-name) u0))
            ;; Upgrade proposals need target
            (and (is-eq proposal-type PROPOSAL-TYPE-UPGRADE) (is-some target))
        ) ERR-INVALID-PROPOSAL)

        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: proposal-type,
            title: title,
            description: description,
            target: target,
            amount: amount,
            parameter-name: parameter-name,
            parameter-value: parameter-value,
            start-block: start-block,
            end-block: end-block,
            votes-for: u0,
            votes-against: u0,
            executed: false,
            execution-block: none,
            cancelled: false
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Cast vote
(define-public (vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (voter-power (default-to u0 (map-get? voting-power tx-sender)))
            (already-voted (default-to false (map-get? has-voted { proposal-id: proposal-id, voter: tx-sender })))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (not already-voted) ERR-ALREADY-VOTED)
        (asserts! (> voter-power u0) ERR-NOT-AUTHORIZED)
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-VOTING-ENDED)
        (asserts! (not (get cancelled proposal)) ERR-PROPOSAL-NOT-FOUND)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-for, power: voter-power }
        )

        (map-set has-voted
            { proposal-id: proposal-id, voter: tx-sender }
            true
        )

        ;; Update proposal vote counts
        (if vote-for
            (map-set proposals proposal-id
                (merge proposal { votes-for: (+ (get votes-for proposal) voter-power) })
            )
            (map-set proposals proposal-id
                (merge proposal { votes-against: (+ (get votes-against proposal) voter-power) })
            )
        )

        (ok true)
    )
)

;; Queue proposal for execution (after voting ends)
(define-public (queue-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (quorum-met (>= (* total-votes u100) (* (var-get total-voting-power) QUORUM-THRESHOLD)))
            (approval-met (>= (* (get votes-for proposal) u100) (* total-votes APPROVAL-THRESHOLD)))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-VOTING-NOT-ENDED)
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)
        (asserts! (not (get cancelled proposal)) ERR-PROPOSAL-NOT-FOUND)
        (asserts! quorum-met ERR-PROPOSAL-FAILED)
        (asserts! approval-met ERR-PROPOSAL-FAILED)

        ;; Set execution block (timelock)
        (map-set proposals proposal-id
            (merge proposal {
                execution-block: (some (+ stacks-block-height (var-get execution-delay)))
            })
        )

        (ok true)
    )
)

;; Execute proposal
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (exec-block (unwrap! (get execution-block proposal) ERR-TIMELOCK-NOT-EXPIRED))
        )
        (asserts! (not (var-get is-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (>= stacks-block-height exec-block) ERR-TIMELOCK-NOT-EXPIRED)
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)
        (asserts! (not (get cancelled proposal)) ERR-PROPOSAL-NOT-FOUND)

        ;; Check if proposal hasn't expired (30 days after timelock)
        (asserts! (< stacks-block-height (+ exec-block u4320)) ERR-PROPOSAL-EXPIRED)

        ;; Execute based on proposal type
        (try! (execute-by-type proposal proposal-id))

        ;; Mark as executed
        (map-set proposals proposal-id
            (merge proposal { executed: true })
        )

        (ok true)
    )
)

;; Cancel proposal (only by proposer or governance)
(define-public (cancel-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        )
        (asserts! (or
            (is-eq tx-sender (get proposer proposal))
            (is-eq tx-sender CONTRACT-OWNER)
        ) ERR-NOT-AUTHORIZED)
        (asserts! (not (get executed proposal)) ERR-ALREADY-EXECUTED)

        (map-set proposals proposal-id
            (merge proposal { cancelled: true })
        )

        (ok true)
    )
)

;; Deposit to treasury
(define-public (deposit-treasury (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-PARAMETER)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set treasury-balance (+ (var-get treasury-balance) amount))
        (ok true)
    )
)

;; Emergency pause (only owner)
(define-public (pause-contract (paused bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set is-paused paused)
        (ok true)
    )
)

;; read only functions
;;

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (has-user-voted (proposal-id uint) (voter principal))
    (default-to false (map-get? has-voted { proposal-id: proposal-id, voter: voter }))
)

(define-read-only (get-voting-power (account principal))
    (default-to u0 (map-get? voting-power account))
)

(define-read-only (get-proposal-count)
    (var-get proposal-count)
)

(define-read-only (get-treasury-balance)
    (var-get treasury-balance)
)

(define-read-only (get-total-voting-power)
    (var-get total-voting-power)
)

(define-read-only (get-governance-parameters)
    {
        min-proposal-threshold: (var-get min-proposal-threshold),
        execution-delay: (var-get execution-delay),
        voting-period: (var-get voting-period),
        quorum-threshold: QUORUM-THRESHOLD,
        approval-threshold: APPROVAL-THRESHOLD
    }
)

(define-read-only (is-proposal-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (let
                (
                    (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                    (quorum-met (>= (* total-votes u100) (* (var-get total-voting-power) QUORUM-THRESHOLD)))
                    (approval-met (>= (* (get votes-for proposal) u100) (* total-votes APPROVAL-THRESHOLD)))
                )
                (and quorum-met approval-met)
            )
        false
    )
)

(define-read-only (can-execute-proposal (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
            (match (get execution-block proposal)
                exec-block
                    (and
                        (>= stacks-block-height exec-block)
                        (not (get executed proposal))
                        (not (get cancelled proposal))
                        (< stacks-block-height (+ exec-block u4320))
                    )
                false
            )
        false
    )
)

;; private functions
;;

(define-private (execute-by-type (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target: (optional principal),
    amount: uint,
    parameter-name: (string-ascii 50),
    parameter-value: uint,
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    execution-block: (optional uint),
    cancelled: bool
}) (proposal-id uint))
    (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-TREASURY)
        (execute-treasury-proposal proposal proposal-id)
        (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-PARAMETER)
            (execute-parameter-proposal proposal)
            (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-UPGRADE)
                (execute-upgrade-proposal proposal)
                ERR-INVALID-PROPOSAL
            )
        )
    )
)

(define-private (execute-treasury-proposal (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target: (optional principal),
    amount: uint,
    parameter-name: (string-ascii 50),
    parameter-value: uint,
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    execution-block: (optional uint),
    cancelled: bool
}) (proposal-id uint))
    (let
        (
            (recipient (unwrap! (get target proposal) ERR-INVALID-PROPOSAL))
            (amount (get amount proposal))
        )
        (asserts! (<= amount (var-get treasury-balance)) ERR-INSUFFICIENT-BALANCE)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set treasury-balance (- (var-get treasury-balance) amount))
        (ok true)
    )
)

(define-private (execute-parameter-proposal (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target: (optional principal),
    amount: uint,
    parameter-name: (string-ascii 50),
    parameter-value: uint,
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    execution-block: (optional uint),
    cancelled: bool
}))
    (let
        (
            (param-name (get parameter-name proposal))
            (param-value (get parameter-value proposal))
        )
        ;; Update governance parameters
        (if (is-eq param-name "min-proposal-threshold")
            (begin (var-set min-proposal-threshold param-value) (ok true))
            (if (is-eq param-name "execution-delay")
                (begin (var-set execution-delay param-value) (ok true))
                (if (is-eq param-name "voting-period")
                    (begin (var-set voting-period param-value) (ok true))
                    (if (is-eq param-name "total-voting-power")
                        (begin (var-set total-voting-power param-value) (ok true))
                        ERR-INVALID-PARAMETER
                    )
                )
            )
        )
    )
)

(define-private (execute-upgrade-proposal (proposal {
    proposer: principal,
    proposal-type: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target: (optional principal),
    amount: uint,
    parameter-name: (string-ascii 50),
    parameter-value: uint,
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    execution-block: (optional uint),
    cancelled: bool
}))
    ;; Protocol upgrade logic - in production would involve contract migration
    ;; For now, just mark as executed
    (ok true)
)
