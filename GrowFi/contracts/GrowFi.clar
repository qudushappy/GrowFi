;; GrowFi - Agricultural Yield Farming Protocol
;; A decentralized farming protocol for growing digital crops on Stacks blockchain

;; Error codes
(define-constant err-farmer-only (err u200))
(define-constant err-not-authorized (err u201))
(define-constant err-insufficient-seeds (err u202))
(define-constant err-invalid-seeds (err u203))
(define-constant err-field-not-found (err u204))
(define-constant err-already-farming (err u205))
(define-constant err-not-farming (err u206))
(define-constant err-invalid-field (err u207))
(define-constant err-farm-closed (err u208))
(define-constant err-invalid-season (err u209))
(define-constant err-crop-not-ready (err u210))

;; Farm owner
(define-data-var farm-owner principal tx-sender)
(define-data-var farm-status bool false)

;; Field configuration
(define-map crop-fields
  { field-id: uint }
  {
    crop-name: (string-ascii 32),
    growth-rate: uint,
    min-seeds: uint,
    harvest-time: uint,
    total-planted: uint,
    fertile: bool
  }
)

;; Farmer crops
(define-map farmer-plots
  { farmer: principal, field-id: uint }
  {
    seeds-planted: uint,
    plant-time: uint,
    last-harvest: uint,
    crops-grown: uint
  }
)

;; Field counter
(define-data-var field-counter uint u0)

;; Total farm treasury
(define-data-var farm-treasury uint u0)

;; Fertilizer reserve
(define-data-var fertilizer-reserve uint u0)

;; Read-only functions

;; Get farm owner
(define-read-only (get-farm-owner)
  (var-get farm-owner)
)

;; Check if farm is closed
(define-read-only (is-farm-closed)
  (var-get farm-status)
)

;; Get field information
(define-read-only (get-field-info (field-id uint))
  (map-get? crop-fields { field-id: field-id })
)

;; Get farmer plot information
(define-read-only (get-farmer-plot (farmer principal) (field-id uint))
  (map-get? farmer-plots { farmer: farmer, field-id: field-id })
)

;; Calculate ready harvest
(define-read-only (calculate-ready-harvest (farmer principal) (field-id uint))
  (let
    (
      (plot-info (unwrap! (get-farmer-plot farmer field-id) (err u0)))
      (field-info (unwrap! (get-field-info field-id) (err u0)))
      (current-season stacks-block-height)
      (season-diff (- current-season (get last-harvest plot-info)))
      (planted-amount (get seeds-planted plot-info))
      (growth-rate (get growth-rate field-info))
    )
    (ok (/ (* planted-amount growth-rate season-diff) u52560)) ;; Annual growth rate calculation
  )
)

;; Get total fields count
(define-read-only (get-total-fields)
  (var-get field-counter)
)

;; Get farm treasury
(define-read-only (get-farm-treasury)
  (var-get farm-treasury)
)

;; Get fertilizer reserve
(define-read-only (get-fertilizer-reserve)
  (var-get fertilizer-reserve)
)

;; Private functions

;; Check if caller is farm owner
(define-private (is-farm-owner (caller principal))
  (is-eq caller (var-get farm-owner))
)

;; Update farmer harvest
(define-private (update-farmer-harvest (farmer principal) (field-id uint))
  (let
    (
      (ready-harvest (unwrap! (calculate-ready-harvest farmer field-id) (err u0)))
      (plot-info (unwrap! (get-farmer-plot farmer field-id) (err u0)))
      (current-season stacks-block-height)
    )
    (map-set farmer-plots
      { farmer: farmer, field-id: field-id }
      (merge plot-info {
        last-harvest: current-season,
        crops-grown: (+ (get crops-grown plot-info) ready-harvest)
      })
    )
    (ok ready-harvest)
  )
)

;; Public functions

;; Create a new crop field (owner only)
(define-public (create-field (crop-name (string-ascii 32)) (growth-rate uint) (min-seeds uint) (harvest-time uint))
  (let
    (
      (new-field-id (+ (var-get field-counter) u1))
    )
    (asserts! (is-farm-owner tx-sender) err-farmer-only)
    (asserts! (not (var-get farm-status)) err-farm-closed)
    (asserts! (> growth-rate u0) err-invalid-seeds)
    (asserts! (> min-seeds u0) err-invalid-seeds)
    
    (map-set crop-fields
      { field-id: new-field-id }
      {
        crop-name: crop-name,
        growth-rate: growth-rate,
        min-seeds: min-seeds,
        harvest-time: harvest-time,
        total-planted: u0,
        fertile: true
      }
    )
    (var-set field-counter new-field-id)
    (ok new-field-id)
  )
)

;; Plant seeds in a field
(define-public (plant-seeds (field-id uint) (seeds uint))
  (let
    (
      (field-info (unwrap! (get-field-info field-id) err-field-not-found))
      (current-season stacks-block-height)
      (existing-plot (map-get? farmer-plots { farmer: tx-sender, field-id: field-id }))
    )
    (asserts! (not (var-get farm-status)) err-farm-closed)
    (asserts! (get fertile field-info) err-invalid-field)
    (asserts! (>= seeds (get min-seeds field-info)) err-invalid-seeds)
    (asserts! (>= (stx-get-balance tx-sender) seeds) err-insufficient-seeds)
    (asserts! (is-none existing-plot) err-already-farming)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? seeds tx-sender (as-contract tx-sender)))
    
    ;; Update farm treasury
    (var-set farm-treasury (+ (var-get farm-treasury) seeds))
    
    ;; Update field total planted
    (map-set crop-fields
      { field-id: field-id }
      (merge field-info { total-planted: (+ (get total-planted field-info) seeds) })
    )
    
    ;; Create plot record
    (map-set farmer-plots
      { farmer: tx-sender, field-id: field-id }
      {
        seeds-planted: seeds,
        plant-time: current-season,
        last-harvest: current-season,
        crops-grown: u0
      }
    )
    
    (ok true)
  )
)

;; Uproot and withdraw seeds from a field
(define-public (uproot-seeds (field-id uint))
  (let
    (
      (plot-info (unwrap! (get-farmer-plot tx-sender field-id) err-not-farming))
      (field-info (unwrap! (get-field-info field-id) err-field-not-found))
      (current-season stacks-block-height)
      (planted-amount (get seeds-planted plot-info))
      (ready-season (+ (get plant-time plot-info) (get harvest-time field-info)))
    )
    (asserts! (not (var-get farm-status)) err-farm-closed)
    (asserts! (>= current-season ready-season) err-crop-not-ready)
    
    ;; Update harvest before uprooting
    (try! (update-farmer-harvest tx-sender field-id))
    
    ;; Transfer planted amount back to farmer
    (try! (as-contract (stx-transfer? planted-amount tx-sender tx-sender)))
    
    ;; Update farm treasury
    (var-set farm-treasury (- (var-get farm-treasury) planted-amount))
    
    ;; Update field total planted
    (map-set crop-fields
      { field-id: field-id }
      (merge field-info { total-planted: (- (get total-planted field-info) planted-amount) })
    )
    
    ;; Remove plot record
    (map-delete farmer-plots { farmer: tx-sender, field-id: field-id })
    
    (ok planted-amount)
  )
)

;; Harvest grown crops
(define-public (harvest-crops (field-id uint))
  (let
    (
      (plot-info (unwrap! (get-farmer-plot tx-sender field-id) err-not-farming))
      (ready-harvest (unwrap! (calculate-ready-harvest tx-sender field-id) (err u0)))
      (total-harvest (+ ready-harvest (get crops-grown plot-info)))
    )
    (asserts! (not (var-get farm-status)) err-farm-closed)
    (asserts! (> total-harvest u0) err-invalid-seeds)
    (asserts! (>= (var-get fertilizer-reserve) total-harvest) err-insufficient-seeds)
    
    ;; Transfer harvest to farmer
    (try! (as-contract (stx-transfer? total-harvest tx-sender tx-sender)))
    
    ;; Update fertilizer reserve
    (var-set fertilizer-reserve (- (var-get fertilizer-reserve) total-harvest))
    
    ;; Reset farmer harvest
    (let
      (
        (current-season stacks-block-height)
      )
      (map-set farmer-plots
        { farmer: tx-sender, field-id: field-id }
        (merge plot-info {
          last-harvest: current-season,
          crops-grown: u0
        })
      )
    )
    
    (ok total-harvest)
  )
)

;; Add fertilizer to reserve (owner only)
(define-public (add-fertilizer (amount uint))
  (begin
    (asserts! (is-farm-owner tx-sender) err-farmer-only)
    (asserts! (> amount u0) err-invalid-seeds)
    (asserts! (>= (stx-get-balance tx-sender) amount) err-insufficient-seeds)
    
    ;; Transfer STX to contract for fertilizer
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update fertilizer reserve
    (var-set fertilizer-reserve (+ (var-get fertilizer-reserve) amount))
    
    (ok true)
  )
)

;; Update field settings (owner only)
(define-public (update-field (field-id uint) (growth-rate uint) (fertile bool))
  (let
    (
      (field-info (unwrap! (get-field-info field-id) err-field-not-found))
    )
    (asserts! (is-farm-owner tx-sender) err-farmer-only)
    (asserts! (> growth-rate u0) err-invalid-seeds)
    
    (map-set crop-fields
      { field-id: field-id }
      (merge field-info {
        growth-rate: growth-rate,
        fertile: fertile
      })
    )
    
    (ok true)
  )
)

;; Open/close farm (owner only)
(define-public (toggle-farm-status)
  (begin
    (asserts! (is-farm-owner tx-sender) err-farmer-only)
    (var-set farm-status (not (var-get farm-status)))
    (ok (var-get farm-status))
  )
)

;; Transfer farm ownership (owner only)
(define-public (transfer-farm-ownership (new-farmer principal))
  (begin
    (asserts! (is-farm-owner tx-sender) err-farmer-only)
    (var-set farm-owner new-farmer)
    (ok true)
  )
)

;; Emergency harvest (owner only) - for farm upgrades or emergencies
(define-public (emergency-harvest (amount uint))
  (begin
    (asserts! (is-farm-owner tx-sender) err-farmer-only)
    (asserts! (>= (var-get farm-treasury) amount) err-insufficient-seeds)
    
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (var-set farm-treasury (- (var-get farm-treasury) amount))
    
    (ok amount)
  )
)