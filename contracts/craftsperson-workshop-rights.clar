;; Craftsperson Workshop Rights Contract
;; Community woodworking space access and traditional technique protection
;; Manages workshop sovereignty and democratic resource governance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only u200)
(define-constant err-unauthorized u201)
(define-constant err-not-found u202)
(define-constant err-already-exists u203)
(define-constant err-invalid-input u204)
(define-constant err-insufficient-rights u205)
(define-constant err-time-conflict u206)
(define-constant err-workshop-full u207)
(define-constant err-not-verified u208)
(define-constant err-already-voted u209)

;; Data Variables
(define-data-var workshop-id-counter uint u0)
(define-data-var reservation-id-counter uint u0)
(define-data-var proposal-id-counter uint u0)
(define-data-var total-workshops uint u0)
(define-data-var total-verified-craftspeople uint u0)
(define-data-var active-reservations uint u0)

;; Data Maps
;; Workshop locations and facilities
(define-map workshops
  { workshop-id: uint }
  {
    name: (string-ascii 100),
    location: (string-ascii 150),
    capacity: uint,
    tools-available: (string-ascii 300),
    specialization: (string-ascii 50),
    hourly-rate: uint,
    managed-by: principal,
    created-at: uint,
    active: bool
  }
)

;; Verified craftsperson access rights
(define-map craftsperson-rights
  { craftsperson: principal }
  {
    verification-level: uint,
    specializations: (string-ascii 100),
    monthly-hours-guaranteed: uint,
    hours-used-current-month: uint,
    sovereignty-score: uint,
    verified-at: uint,
    verified-by: principal,
    active: bool
  }
)

;; Workshop time reservations
(define-map reservations
  { reservation-id: uint }
  {
    craftsperson: principal,
    workshop-id: uint,
    start-time: uint,
    end-time: uint,
    purpose: (string-ascii 200),
    technique-being-practiced: (string-ascii 100),
    status: (string-ascii 20),
    created-at: uint,
    priority-level: uint
  }
)

;; Tool ownership and sharing registry
(define-map tool-registry
  { tool-id: uint }
  {
    owner: principal,
    tool-name: (string-ascii 100),
    tool-type: (string-ascii 50),
    shared: bool,
    workshop-location: uint,
    maintenance-schedule: uint,
    last-maintained: uint
  }
)

;; Governance proposals for workshop rules and policies
(define-map workshop-proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: (string-ascii 50),
    title: (string-ascii 100),
    description: (string-ascii 400),
    target-workshop: (optional uint),
    created-at: uint,
    voting-deadline: uint,
    votes-for: uint,
    votes-against: uint,
    status: (string-ascii 20)
  }
)

;; Voting records for governance
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

;; Workshop usage statistics
(define-map workshop-usage
  { workshop-id: uint, month: uint }
  {
    total-hours-reserved: uint,
    unique-craftspeople: uint,
    traditional-technique-hours: uint,
    community-project-hours: uint
  }
)

;; Public Functions

;; Verify a craftsperson for workshop access rights
(define-public (verify-craftsperson-rights (craftsperson principal)
                                          (verification-level uint)
                                          (specializations (string-ascii 100))
                                          (monthly-hours uint))
  (let (
    (current-block stacks-block-height)
  )
    ;; Only contract owner or verified masters can verify others initially
    (asserts! (or (is-eq tx-sender contract-owner) (is-verified-master tx-sender)) (err err-unauthorized))
    (asserts! (and (>= verification-level u1) (<= verification-level u5)) (err err-invalid-input))
    (asserts! (> monthly-hours u0) (err err-invalid-input))
    ;; Check if already verified
    (match (map-get? craftsperson-rights { craftsperson: craftsperson })
      existing (err err-already-exists)
      (begin
        (map-set craftsperson-rights { craftsperson: craftsperson }
          {
            verification-level: verification-level,
            specializations: specializations,
            monthly-hours-guaranteed: monthly-hours,
            hours-used-current-month: u0,
            sovereignty-score: (* verification-level u20),
            verified-at: current-block,
            verified-by: tx-sender,
            active: true
          }
        )
        (var-set total-verified-craftspeople (+ (var-get total-verified-craftspeople) u1))
        (ok true)
      )
    )
  )
)

;; Register a new workshop space
(define-public (register-workshop (name (string-ascii 100))
                                (location (string-ascii 150))
                                (capacity uint)
                                (tools-available (string-ascii 300))
                                (specialization (string-ascii 50))
                                (hourly-rate uint))
  (let (
    (new-workshop-id (+ (var-get workshop-id-counter) u1))
    (current-block stacks-block-height)
  )
    ;; Validate inputs
    (asserts! (> (len name) u0) (err err-invalid-input))
    (asserts! (> capacity u0) (err err-invalid-input))
    ;; Only verified craftspeople can register workshops
    (asserts! (is-verified-craftsperson tx-sender) (err err-not-verified))
    ;; Create workshop record
    (map-set workshops { workshop-id: new-workshop-id }
      {
        name: name,
        location: location,
        capacity: capacity,
        tools-available: tools-available,
        specialization: specialization,
        hourly-rate: hourly-rate,
        managed-by: tx-sender,
        created-at: current-block,
        active: true
      }
    )
    ;; Update counters
    (var-set workshop-id-counter new-workshop-id)
    (var-set total-workshops (+ (var-get total-workshops) u1))
    (ok new-workshop-id)
  )
)

;; Reserve workshop time
(define-public (reserve-workshop-time (workshop-id uint)
                                    (start-time uint)
                                    (end-time uint)
                                    (purpose (string-ascii 200))
                                    (technique-being-practiced (string-ascii 100)))
  (let (
    (workshop (unwrap! (map-get? workshops { workshop-id: workshop-id }) (err err-not-found)))
    (user-rights (unwrap! (map-get? craftsperson-rights { craftsperson: tx-sender }) (err err-not-verified)))
    (new-reservation-id (+ (var-get reservation-id-counter) u1))
    (current-block stacks-block-height)
    (duration (- end-time start-time))
    (priority-level (get-reservation-priority tx-sender technique-being-practiced))
  )
    ;; Validate reservation
    (asserts! (> end-time start-time) (err err-invalid-input))
    (asserts! (>= start-time current-block) (err err-invalid-input))
    (asserts! (get active user-rights) (err err-not-verified))
    (asserts! (get active workshop) (err err-not-found))
    ;; Check if craftsperson has remaining hours
    (asserts! (check-available-hours tx-sender duration) (err err-insufficient-rights))
    ;; Check for time conflicts (simplified)
    (asserts! (not (has-time-conflict workshop-id start-time end-time)) (err err-time-conflict))
    ;; Create reservation
    (map-set reservations { reservation-id: new-reservation-id }
      {
        craftsperson: tx-sender,
        workshop-id: workshop-id,
        start-time: start-time,
        end-time: end-time,
        purpose: purpose,
        technique-being-practiced: technique-being-practiced,
        status: "confirmed",
        created-at: current-block,
        priority-level: priority-level
      }
    )
    ;; Update craftsperson hours usage
    (update-hours-usage tx-sender duration)
    ;; Update counters
    (var-set reservation-id-counter new-reservation-id)
    (var-set active-reservations (+ (var-get active-reservations) u1))
    (ok new-reservation-id)
  )
)

;; Register tool ownership in workshop
(define-public (register-tool (tool-name (string-ascii 100))
                            (tool-type (string-ascii 50))
                            (workshop-location uint)
                            (shared bool))
  (let (
    (tool-id (+ (var-get reservation-id-counter) u1)) ;; Reuse counter for simplicity
    (current-block stacks-block-height)
  )
    ;; Only verified craftspeople can register tools
    (asserts! (is-verified-craftsperson tx-sender) (err err-not-verified))
    ;; Validate workshop exists
    (unwrap! (map-get? workshops { workshop-id: workshop-location }) (err err-not-found))
    ;; Register tool
    (map-set tool-registry { tool-id: tool-id }
      {
        owner: tx-sender,
        tool-name: tool-name,
        tool-type: tool-type,
        shared: shared,
        workshop-location: workshop-location,
        maintenance-schedule: (+ current-block u2160), ;; 30 days
        last-maintained: current-block
      }
    )
    (ok tool-id)
  )
)

;; Submit governance proposal for workshop policies
(define-public (submit-proposal (proposal-type (string-ascii 50))
                              (title (string-ascii 100))
                              (description (string-ascii 400))
                              (target-workshop (optional uint))
                              (voting-duration uint))
  (let (
    (new-proposal-id (+ (var-get proposal-id-counter) u1))
    (current-block stacks-block-height)
    (deadline (+ current-block voting-duration))
  )
    ;; Only verified craftspeople can submit proposals
    (asserts! (is-verified-craftsperson tx-sender) (err err-not-verified))
    (asserts! (> voting-duration u0) (err err-invalid-input))
    ;; Create proposal
    (map-set workshop-proposals { proposal-id: new-proposal-id }
      {
        proposer: tx-sender,
        proposal-type: proposal-type,
        title: title,
        description: description,
        target-workshop: target-workshop,
        created-at: current-block,
        voting-deadline: deadline,
        votes-for: u0,
        votes-against: u0,
        status: "active"
      }
    )
    ;; Update counter
    (var-set proposal-id-counter new-proposal-id)
    (ok new-proposal-id)
  )
)

;; Vote on a governance proposal
(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let (
    (proposal (unwrap! (map-get? workshop-proposals { proposal-id: proposal-id }) (err err-not-found)))
    (current-block stacks-block-height)
  )
    ;; Only verified craftspeople can vote
    (asserts! (is-verified-craftsperson tx-sender) (err err-not-verified))
    ;; Check if proposal is still active
    (asserts! (is-eq (get status proposal) "active") (err err-unauthorized))
    (asserts! (< current-block (get voting-deadline proposal)) (err err-unauthorized))
    ;; Check if already voted
    (match (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })
      existing (err err-already-voted)
      (begin
        ;; Record vote
        (map-set proposal-votes { proposal-id: proposal-id, voter: tx-sender }
          { vote: support, voted-at: current-block }
        )
        ;; Update proposal vote counts
        (map-set workshop-proposals { proposal-id: proposal-id }
          (merge proposal {
            votes-for: (+ (get votes-for proposal) (if support u1 u0)),
            votes-against: (+ (get votes-against proposal) (if support u0 u1))
          })
        )
        (ok true)
      )
    )
  )
)

;; Cancel a reservation
(define-public (cancel-reservation (reservation-id uint))
  (let (
    (reservation (unwrap! (map-get? reservations { reservation-id: reservation-id }) (err err-not-found)))
  )
    ;; Only reservation owner can cancel
    (asserts! (is-eq (get craftsperson reservation) tx-sender) (err err-unauthorized))
    ;; Only cancel future reservations
    (asserts! (> (get start-time reservation) stacks-block-height) (err err-unauthorized))
    ;; Update reservation status
    (map-set reservations { reservation-id: reservation-id }
      (merge reservation { status: "cancelled" })
    )
    ;; Refund hours to craftsperson
    (let (
      (duration (- (get end-time reservation) (get start-time reservation)))
      (user-rights (unwrap! (map-get? craftsperson-rights { craftsperson: tx-sender }) (err err-not-found)))
    )
      (map-set craftsperson-rights { craftsperson: tx-sender }
        (merge user-rights {
          hours-used-current-month: (- (get hours-used-current-month user-rights) duration)
        })
      )
    )
    (var-set active-reservations (- (var-get active-reservations) u1))
    (ok true)
  )
)

;; Read-only Functions

;; Get workshop details
(define-read-only (get-workshop (workshop-id uint))
  (map-get? workshops { workshop-id: workshop-id })
)

;; Get craftsperson rights
(define-read-only (get-craftsperson-rights (craftsperson principal))
  (map-get? craftsperson-rights { craftsperson: craftsperson })
)

;; Get reservation details
(define-read-only (get-reservation (reservation-id uint))
  (map-get? reservations { reservation-id: reservation-id })
)

;; Get tool details
(define-read-only (get-tool (tool-id uint))
  (map-get? tool-registry { tool-id: tool-id })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? workshop-proposals { proposal-id: proposal-id })
)

;; Get workshop system statistics
(define-read-only (get-workshop-stats)
  {
    total-workshops: (var-get total-workshops),
    total-verified-craftspeople: (var-get total-verified-craftspeople),
    active-reservations: (var-get active-reservations)
  }
)

;; Check if user has verified craftsperson rights
(define-read-only (check-craftsperson-verification (craftsperson principal))
  (match (map-get? craftsperson-rights { craftsperson: craftsperson })
    rights (get active rights)
    false
  )
)

;; Private Functions

;; Check if user is verified craftsperson
(define-private (is-verified-craftsperson (user principal))
  (match (map-get? craftsperson-rights { craftsperson: user })
    rights (get active rights)
    false
  )
)

;; Check if user is verified master (simplified)
(define-private (is-verified-master (user principal))
  (match (map-get? craftsperson-rights { craftsperson: user })
    rights (and (get active rights) (>= (get verification-level rights) u4))
    false
  )
)

;; Check available hours for craftsperson
(define-private (check-available-hours (craftsperson principal) (duration uint))
  (match (map-get? craftsperson-rights { craftsperson: craftsperson })
    rights 
      (let (
        (remaining-hours (- (get monthly-hours-guaranteed rights) (get hours-used-current-month rights)))
      )
        (>= remaining-hours duration)
      )
    false
  )
)

;; Update hours usage for craftsperson
(define-private (update-hours-usage (craftsperson principal) (hours uint))
  (match (map-get? craftsperson-rights { craftsperson: craftsperson })
    rights 
      (begin
        (map-set craftsperson-rights { craftsperson: craftsperson }
          (merge rights {
            hours-used-current-month: (+ (get hours-used-current-month rights) hours)
          })
        )
        true
      )
    false
  )
)

;; Check for time conflicts (simplified)
(define-private (has-time-conflict (workshop-id uint) (start-time uint) (end-time uint))
  ;; Simplified implementation - in production would check all existing reservations
  false
)

;; Get reservation priority based on craftsperson and technique
(define-private (get-reservation-priority (craftsperson principal) (technique (string-ascii 100)))
  (match (map-get? craftsperson-rights { craftsperson: craftsperson })
    rights 
      (+ (get verification-level rights) 
         (if (> (len technique) u0) u1 u0)) ;; Bonus for traditional techniques
    u1
  )
)
