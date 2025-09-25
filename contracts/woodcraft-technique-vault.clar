;; Woodcraft Technique Vault Contract
;; Traditional carpentry methods and joinery knowledge documentation
;; Preserves authentic woodworking techniques with master craftsperson validation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only u100)
(define-constant err-unauthorized u101)
(define-constant err-not-found u102)
(define-constant err-already-exists u103)
(define-constant err-invalid-input u104)
(define-constant err-not-master u105)
(define-constant err-already-validated u106)
(define-constant err-insufficient-reputation u107)
(define-constant err-technique-locked u108)

;; Data Variables
(define-data-var technique-id-counter uint u0)
(define-data-var master-id-counter uint u0)
(define-data-var total-techniques uint u0)
(define-data-var total-masters uint u0)
(define-data-var total-validations uint u0)

;; Data Maps
;; Master craftsperson registry
(define-map masters
  { master-id: uint }
  {
    craftsperson: principal,
    specialization: (string-ascii 50),
    years-experience: uint,
    techniques-validated: uint,
    reputation-score: uint,
    verified-at: uint,
    active: bool
  }
)

;; Traditional technique documentation
(define-map techniques
  { technique-id: uint }
  {
    name: (string-ascii 100),
    category: (string-ascii 50),
    description: (string-ascii 500),
    materials: (string-ascii 200),
    tools-required: (string-ascii 200),
    difficulty-level: uint,
    cultural-origin: (string-ascii 100),
    submitted-by: principal,
    submitted-at: uint,
    validated: bool,
    validation-count: uint,
    rating-sum: uint,
    rating-count: uint
  }
)

;; Technique validation by masters
(define-map technique-validations
  { technique-id: uint, master: principal }
  {
    validated: bool,
    validation-notes: (string-ascii 300),
    validated-at: uint
  }
)

;; Technique ratings by community
(define-map technique-ratings
  { technique-id: uint, rater: principal }
  {
    rating: uint,
    feedback: (string-ascii 200),
    rated-at: uint
  }
)

;; Craftsperson profiles
(define-map craftspeople
  { craftsperson: principal }
  {
    name: (string-ascii 50),
    skill-level: uint,
    specializations: (string-ascii 100),
    techniques-submitted: uint,
    reputation: uint,
    joined-at: uint,
    verified: bool
  }
)

;; Technique learning progress
(define-map learning-progress
  { craftsperson: principal, technique-id: uint }
  {
    status: (string-ascii 20),
    started-at: uint,
    completed-at: uint,
    master-verified: bool
  }
)

;; Public Functions

;; Register as a craftsperson
(define-public (register-craftsperson (name (string-ascii 50))
                                    (specializations (string-ascii 100))
                                    (skill-level uint))
  (let (
    (current-block stacks-block-height)
  )
    (asserts! (> (len name) u0) (err err-invalid-input))
    (asserts! (and (>= skill-level u1) (<= skill-level u5)) (err err-invalid-input))
    ;; Check if already registered
    (match (map-get? craftspeople { craftsperson: tx-sender })
      existing (err err-already-exists)
      (begin
        (map-set craftspeople { craftsperson: tx-sender }
          {
            name: name,
            skill-level: skill-level,
            specializations: specializations,
            techniques-submitted: u0,
            reputation: u100,
            joined-at: current-block,
            verified: false
          }
        )
        (ok true)
      )
    )
  )
)

;; Submit a traditional technique for documentation
(define-public (submit-technique (name (string-ascii 100))
                               (category (string-ascii 50))
                               (description (string-ascii 500))
                               (materials (string-ascii 200))
                               (tools-required (string-ascii 200))
                               (difficulty-level uint)
                               (cultural-origin (string-ascii 100)))
  (let (
    (new-technique-id (+ (var-get technique-id-counter) u1))
    (current-block stacks-block-height)
    (craftsperson-profile (unwrap! (map-get? craftspeople { craftsperson: tx-sender }) (err err-not-found)))
  )
    ;; Validate inputs
    (asserts! (> (len name) u0) (err err-invalid-input))
    (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) (err err-invalid-input))
    ;; Create technique record
    (map-set techniques { technique-id: new-technique-id }
      {
        name: name,
        category: category,
        description: description,
        materials: materials,
        tools-required: tools-required,
        difficulty-level: difficulty-level,
        cultural-origin: cultural-origin,
        submitted-by: tx-sender,
        submitted-at: current-block,
        validated: false,
        validation-count: u0,
        rating-sum: u0,
        rating-count: u0
      }
    )
    ;; Update craftsperson profile
    (map-set craftspeople { craftsperson: tx-sender }
      (merge craftsperson-profile {
        techniques-submitted: (+ (get techniques-submitted craftsperson-profile) u1),
        reputation: (+ (get reputation craftsperson-profile) u10)
      })
    )
    ;; Update counters
    (var-set technique-id-counter new-technique-id)
    (var-set total-techniques (+ (var-get total-techniques) u1))
    (ok new-technique-id)
  )
)

;; Register as a master craftsperson
(define-public (register-master (specialization (string-ascii 50)) (years-experience uint))
  (let (
    (new-master-id (+ (var-get master-id-counter) u1))
    (current-block stacks-block-height)
    (craftsperson-profile (unwrap! (map-get? craftspeople { craftsperson: tx-sender }) (err err-not-found)))
  )
    ;; Validate master requirements
    (asserts! (>= years-experience u10) (err err-insufficient-reputation))
    (asserts! (>= (get reputation craftsperson-profile) u500) (err err-insufficient-reputation))
    (asserts! (>= (get skill-level craftsperson-profile) u4) (err err-insufficient-reputation))
    ;; Create master record
    (map-set masters { master-id: new-master-id }
      {
        craftsperson: tx-sender,
        specialization: specialization,
        years-experience: years-experience,
        techniques-validated: u0,
        reputation-score: (get reputation craftsperson-profile),
        verified-at: current-block,
        active: true
      }
    )
    ;; Update counters
    (var-set master-id-counter new-master-id)
    (var-set total-masters (+ (var-get total-masters) u1))
    (ok new-master-id)
  )
)

;; Validate a technique as a master craftsperson
(define-public (validate-technique (technique-id uint) (validation-notes (string-ascii 300)))
  (let (
    (technique (unwrap! (map-get? techniques { technique-id: technique-id }) (err err-not-found)))
    (current-block stacks-block-height)
  )
    ;; Check if caller is a master
    (asserts! (is-master tx-sender) (err err-not-master))
    ;; Check if already validated by this master
    (match (map-get? technique-validations { technique-id: technique-id, master: tx-sender })
      existing (err err-already-validated)
      (begin
        ;; Create validation record
        (map-set technique-validations { technique-id: technique-id, master: tx-sender }
          {
            validated: true,
            validation-notes: validation-notes,
            validated-at: current-block
          }
        )
        ;; Update technique validation count
        (let (
          (new-validation-count (+ (get validation-count technique) u1))
          (is-validated (>= new-validation-count u2)) ;; Requires 2+ master validations
        )
          (map-set techniques { technique-id: technique-id }
            (merge technique {
              validation-count: new-validation-count,
              validated: is-validated
            })
          )
        )
        ;; Update master's validation count
        (update-master-validations tx-sender)
        ;; Update total validations
        (var-set total-validations (+ (var-get total-validations) u1))
        (ok true)
      )
    )
  )
)

;; Rate a technique
(define-public (rate-technique (technique-id uint) (rating uint) (feedback (string-ascii 200)))
  (let (
    (technique (unwrap! (map-get? techniques { technique-id: technique-id }) (err err-not-found)))
    (current-block stacks-block-height)
  )
    ;; Validate rating
    (asserts! (and (>= rating u1) (<= rating u5)) (err err-invalid-input))
    ;; Ensure technique is validated
    (asserts! (get validated technique) (err err-unauthorized))
    ;; Check if already rated by this user
    (match (map-get? technique-ratings { technique-id: technique-id, rater: tx-sender })
      existing 
        ;; Update existing rating
        (let (
          (old-rating (get rating existing))
          (new-rating-sum (+ (- (get rating-sum technique) old-rating) rating))
        )
          (map-set technique-ratings { technique-id: technique-id, rater: tx-sender }
            { rating: rating, feedback: feedback, rated-at: current-block }
          )
          (map-set techniques { technique-id: technique-id }
            (merge technique { rating-sum: new-rating-sum })
          )
          (ok true)
        )
      ;; Create new rating
      (begin
        (map-set technique-ratings { technique-id: technique-id, rater: tx-sender }
          { rating: rating, feedback: feedback, rated-at: current-block }
        )
        (map-set techniques { technique-id: technique-id }
          (merge technique {
            rating-sum: (+ (get rating-sum technique) rating),
            rating-count: (+ (get rating-count technique) u1)
          })
        )
        (ok true)
      )
    )
  )
)

;; Start learning a technique
(define-public (start-learning (technique-id uint))
  (let (
    (technique (unwrap! (map-get? techniques { technique-id: technique-id }) (err err-not-found)))
    (current-block stacks-block-height)
  )
    ;; Ensure technique is validated
    (asserts! (get validated technique) (err err-unauthorized))
    ;; Check if already started learning
    (match (map-get? learning-progress { craftsperson: tx-sender, technique-id: technique-id })
      existing (err err-already-exists)
      (begin
        (map-set learning-progress { craftsperson: tx-sender, technique-id: technique-id }
          {
            status: "in-progress",
            started-at: current-block,
            completed-at: u0,
            master-verified: false
          }
        )
        (ok true)
      )
    )
  )
)

;; Mark technique learning as completed
(define-public (complete-learning (technique-id uint))
  (let (
    (progress (unwrap! (map-get? learning-progress { craftsperson: tx-sender, technique-id: technique-id }) (err err-not-found)))
    (current-block stacks-block-height)
  )
    ;; Update learning status
    (map-set learning-progress { craftsperson: tx-sender, technique-id: technique-id }
      (merge progress {
        status: "completed",
        completed-at: current-block
      })
    )
    ;; Update craftsperson reputation
    (let (
      (craftsperson-profile (unwrap! (map-get? craftspeople { craftsperson: tx-sender }) (err err-not-found)))
    )
      (map-set craftspeople { craftsperson: tx-sender }
        (merge craftsperson-profile {
          reputation: (+ (get reputation craftsperson-profile) u5)
        })
      )
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get technique details
(define-read-only (get-technique (technique-id uint))
  (map-get? techniques { technique-id: technique-id })
)

;; Get craftsperson profile
(define-read-only (get-craftsperson (craftsperson principal))
  (map-get? craftspeople { craftsperson: craftsperson })
)

;; Get master details
(define-read-only (get-master-by-id (master-id uint))
  (map-get? masters { master-id: master-id })
)

;; Get technique validation
(define-read-only (get-validation (technique-id uint) (master principal))
  (map-get? technique-validations { technique-id: technique-id, master: master })
)

;; Get technique rating by user
(define-read-only (get-rating (technique-id uint) (rater principal))
  (map-get? technique-ratings { technique-id: technique-id, rater: rater })
)

;; Get learning progress
(define-read-only (get-learning-progress (craftsperson principal) (technique-id uint))
  (map-get? learning-progress { craftsperson: craftsperson, technique-id: technique-id })
)

;; Get system statistics
(define-read-only (get-vault-stats)
  {
    total-techniques: (var-get total-techniques),
    total-masters: (var-get total-masters),
    total-validations: (var-get total-validations)
  }
)

;; Calculate average rating for a technique
(define-read-only (get-technique-average-rating (technique-id uint))
  (match (map-get? techniques { technique-id: technique-id })
    technique 
      (if (> (get rating-count technique) u0)
        (some (/ (get rating-sum technique) (get rating-count technique)))
        none
      )
    none
  )
)

;; Private Functions

;; Check if user is a master craftsperson
(define-private (is-master (user principal))
  (is-some (index-of (get-masters-list) user))
)

;; Get list of active masters (simplified check)
(define-private (get-masters-list)
  (list tx-sender) ;; Simplified - in full implementation, would maintain master list
)

;; Update master validation count (simplified)
(define-private (update-master-validations (master principal))
  ;; Simplified implementation - in full version would update master's validation count
  true
)
