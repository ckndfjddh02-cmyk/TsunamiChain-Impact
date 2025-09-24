;; Marine Ecosystem Recovery Smart Contract
;; Manages coral reef health monitoring, seagrass bed assessment, and marine biodiversity tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-invalid-coordinates (err u301))
(define-constant err-invalid-health-score (err u302))
(define-constant err-site-not-found (err u303))
(define-constant err-already-exists (err u304))
(define-constant err-invalid-coverage (err u305))
(define-constant err-invalid-species-count (err u306))

;; Data Variables
(define-data-var next-reef-site-id uint u1)
(define-data-var next-seagrass-site-id uint u1)
(define-data-var next-biodiversity-record-id uint u1)
(define-data-var next-recovery-assessment-id uint u1)
(define-data-var baseline-coral-coverage uint u80) ;; 80% baseline healthy coverage

;; Data Maps
(define-map coral-reef-sites
  { site-id: uint }
  {
    latitude: int,
    longitude: int,
    depth-meters: uint,
    reef-type: (string-ascii 30), ;; "fringing", "barrier", "atoll", "patch"
    baseline-coverage: uint, ;; Percentage
    current-coverage: uint, ;; Percentage
    health-score: uint, ;; 1-10 scale
    bleaching-level: uint, ;; Percentage
    damage-type: (string-ascii 50),
    established-date: uint,
    last-assessed: uint,
    assessor: principal,
    recovery-stage: (string-ascii 30)
  }
)

(define-map seagrass-beds
  { site-id: uint }
  {
    latitude: int,
    longitude: int,
    depth-meters: uint,
    bed-area-sqm: uint,
    species-type: (string-ascii 40),
    density-score: uint, ;; 1-10 scale
    coverage-percentage: uint,
    blade-length-avg: uint, ;; Centimeters
    health-indicators: (string-ascii 100),
    damage-assessment: (string-ascii 100),
    monitoring-start: uint,
    last-surveyed: uint,
    surveyor: principal
  }
)

(define-map biodiversity-records
  { record-id: uint }
  {
    site-latitude: int,
    site-longitude: int,
    survey-date: uint,
    species-count: uint,
    fish-population: uint,
    invertebrate-count: uint,
    endemic-species: uint,
    threatened-species: uint,
    new-species-observed: uint,
    survey-method: (string-ascii 30), ;; "visual", "photo", "video", "sampling"
    survey-duration: uint, ;; Minutes
    surveyor: principal,
    notes: (string-ascii 150)
  }
)

(define-map recovery-assessments
  { assessment-id: uint }
  {
    site-id: uint,
    site-type: (string-ascii 20), ;; "coral" or "seagrass"
    assessment-date: uint,
    recovery-percentage: uint,
    new-growth: uint, ;; Percentage
    reproduction-signs: bool,
    natural-recruitment: uint, ;; Score 1-10
    human-intervention: (string-ascii 50),
    recovery-timeline: uint, ;; Estimated months to full recovery
    assessor: principal,
    confidence-level: uint ;; 1-10 scale
  }
)

(define-map species-observations
  { site-id: uint, species-name: (string-ascii 50), observation-date: uint }
  {
    population-count: uint,
    behavior-notes: (string-ascii 100),
    health-status: (string-ascii 30),
    breeding-activity: bool,
    observer: principal
  }
)

;; Public Functions

;; Register new coral reef monitoring site
(define-public (register-coral-site (latitude int) (longitude int) (depth-meters uint) (reef-type (string-ascii 30)) (baseline-coverage uint))
  (let
    (
      (site-id (var-get next-reef-site-id))
    )
    (asserts! (and (>= latitude -9000000) (<= latitude 9000000)) err-invalid-coordinates)
    (asserts! (and (>= longitude -18000000) (<= longitude 18000000)) err-invalid-coordinates)
    (asserts! (<= baseline-coverage u100) err-invalid-coverage)
    (asserts! (<= depth-meters u200) err-invalid-coordinates) ;; Max 200m depth for coral
    
    (map-set coral-reef-sites
      { site-id: site-id }
      {
        latitude: latitude,
        longitude: longitude,
        depth-meters: depth-meters,
        reef-type: reef-type,
        baseline-coverage: baseline-coverage,
        current-coverage: baseline-coverage,
        health-score: u10, ;; Start with perfect health
        bleaching-level: u0,
        damage-type: "none",
        established-date: stacks-block-height,
        last-assessed: stacks-block-height,
        assessor: tx-sender,
        recovery-stage: "baseline"
      }
    )
    
    (var-set next-reef-site-id (+ site-id u1))
    (ok site-id)
  )
)

;; Assess coral reef health
(define-public (assess-coral-health (site-id uint) (current-coverage uint) (health-score uint) (bleaching-level uint) (damage-type (string-ascii 50)))
  (let
    (
      (site (unwrap! (map-get? coral-reef-sites { site-id: site-id }) err-site-not-found))
    )
    (asserts! (<= current-coverage u100) err-invalid-coverage)
    (asserts! (and (>= health-score u1) (<= health-score u10)) err-invalid-health-score)
    (asserts! (<= bleaching-level u100) err-invalid-coverage)
    
    (map-set coral-reef-sites
      { site-id: site-id }
      (merge site {
        current-coverage: current-coverage,
        health-score: health-score,
        bleaching-level: bleaching-level,
        damage-type: damage-type,
        last-assessed: stacks-block-height,
        assessor: tx-sender
      })
    )
    
    (ok true)
  )
)

;; Register seagrass bed monitoring site
(define-public (register-seagrass-site (latitude int) (longitude int) (depth-meters uint) (bed-area-sqm uint) (species-type (string-ascii 40)))
  (let
    (
      (site-id (var-get next-seagrass-site-id))
    )
    (asserts! (and (>= latitude -9000000) (<= latitude 9000000)) err-invalid-coordinates)
    (asserts! (and (>= longitude -18000000) (<= longitude 18000000)) err-invalid-coordinates)
    (asserts! (<= depth-meters u50) err-invalid-coordinates) ;; Max 50m depth for seagrass
    
    (map-set seagrass-beds
      { site-id: site-id }
      {
        latitude: latitude,
        longitude: longitude,
        depth-meters: depth-meters,
        bed-area-sqm: bed-area-sqm,
        species-type: species-type,
        density-score: u10,
        coverage-percentage: u100,
        blade-length-avg: u30, ;; 30cm average
        health-indicators: "healthy-baseline",
        damage-assessment: "none",
        monitoring-start: stacks-block-height,
        last-surveyed: stacks-block-height,
        surveyor: tx-sender
      }
    )
    
    (var-set next-seagrass-site-id (+ site-id u1))
    (ok site-id)
  )
)

;; Monitor seagrass bed health
(define-public (monitor-seagrass (site-id uint) (density-score uint) (coverage-percentage uint) (blade-length-avg uint) (health-indicators (string-ascii 100)) (damage-assessment (string-ascii 100)))
  (let
    (
      (site (unwrap! (map-get? seagrass-beds { site-id: site-id }) err-site-not-found))
    )
    (asserts! (and (>= density-score u1) (<= density-score u10)) err-invalid-health-score)
    (asserts! (<= coverage-percentage u100) err-invalid-coverage)
    
    (map-set seagrass-beds
      { site-id: site-id }
      (merge site {
        density-score: density-score,
        coverage-percentage: coverage-percentage,
        blade-length-avg: blade-length-avg,
        health-indicators: health-indicators,
        damage-assessment: damage-assessment,
        last-surveyed: stacks-block-height,
        surveyor: tx-sender
      })
    )
    
    (ok true)
  )
)

;; Document marine biodiversity
(define-public (document-biodiversity (site-latitude int) (site-longitude int) (species-count uint) (fish-population uint) (invertebrate-count uint) (endemic-species uint) (threatened-species uint) (survey-method (string-ascii 30)) (survey-duration uint) (notes (string-ascii 150)))
  (let
    (
      (record-id (var-get next-biodiversity-record-id))
    )
    (asserts! (and (>= site-latitude -9000000) (<= site-latitude 9000000)) err-invalid-coordinates)
    (asserts! (and (>= site-longitude -18000000) (<= site-longitude 18000000)) err-invalid-coordinates)
    
    (map-set biodiversity-records
      { record-id: record-id }
      {
        site-latitude: site-latitude,
        site-longitude: site-longitude,
        survey-date: stacks-block-height,
        species-count: species-count,
        fish-population: fish-population,
        invertebrate-count: invertebrate-count,
        endemic-species: endemic-species,
        threatened-species: threatened-species,
        new-species-observed: u0,
        survey-method: survey-method,
        survey-duration: survey-duration,
        surveyor: tx-sender,
        notes: notes
      }
    )
    
    (var-set next-biodiversity-record-id (+ record-id u1))
    (ok record-id)
  )
)

;; Record species observation
(define-public (record-species-observation (site-id uint) (species-name (string-ascii 50)) (population-count uint) (behavior-notes (string-ascii 100)) (health-status (string-ascii 30)) (breeding-activity bool))
  (begin
    (map-set species-observations
      { site-id: site-id, species-name: species-name, observation-date: stacks-block-height }
      {
        population-count: population-count,
        behavior-notes: behavior-notes,
        health-status: health-status,
        breeding-activity: breeding-activity,
        observer: tx-sender
      }
    )
    
    (ok true)
  )
)

;; Create recovery assessment
(define-public (create-recovery-assessment (site-id uint) (site-type (string-ascii 20)) (recovery-percentage uint) (new-growth uint) (reproduction-signs bool) (natural-recruitment uint) (human-intervention (string-ascii 50)) (recovery-timeline uint) (confidence-level uint))
  (let
    (
      (assessment-id (var-get next-recovery-assessment-id))
    )
    (asserts! (<= recovery-percentage u100) err-invalid-coverage)
    (asserts! (<= new-growth u100) err-invalid-coverage)
    (asserts! (and (>= natural-recruitment u1) (<= natural-recruitment u10)) err-invalid-health-score)
    (asserts! (and (>= confidence-level u1) (<= confidence-level u10)) err-invalid-health-score)
    
    (map-set recovery-assessments
      { assessment-id: assessment-id }
      {
        site-id: site-id,
        site-type: site-type,
        assessment-date: stacks-block-height,
        recovery-percentage: recovery-percentage,
        new-growth: new-growth,
        reproduction-signs: reproduction-signs,
        natural-recruitment: natural-recruitment,
        human-intervention: human-intervention,
        recovery-timeline: recovery-timeline,
        assessor: tx-sender,
        confidence-level: confidence-level
      }
    )
    
    (var-set next-recovery-assessment-id (+ assessment-id u1))
    (ok assessment-id)
  )
)

;; Update coral recovery stage
(define-public (update-coral-recovery-stage (site-id uint) (recovery-stage (string-ascii 30)))
  (let
    (
      (site (unwrap! (map-get? coral-reef-sites { site-id: site-id }) err-site-not-found))
    )
    (asserts! (is-eq (get assessor site) tx-sender) err-owner-only)
    
    (map-set coral-reef-sites
      { site-id: site-id }
      (merge site { recovery-stage: recovery-stage })
    )
    
    (ok true)
  )
)

;; Update baseline coral coverage threshold
(define-public (update-baseline-coverage (new-baseline uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-baseline u100) err-invalid-coverage)
    (var-set baseline-coral-coverage new-baseline)
    (ok new-baseline)
  )
)

;; Read-only functions

;; Get coral reef site information
(define-read-only (get-coral-site (site-id uint))
  (map-get? coral-reef-sites { site-id: site-id })
)

;; Get seagrass bed information
(define-read-only (get-seagrass-site (site-id uint))
  (map-get? seagrass-beds { site-id: site-id })
)

;; Get biodiversity record
(define-read-only (get-biodiversity-record (record-id uint))
  (map-get? biodiversity-records { record-id: record-id })
)

;; Get recovery assessment
(define-read-only (get-recovery-assessment (assessment-id uint))
  (map-get? recovery-assessments { assessment-id: assessment-id })
)

;; Get species observation
(define-read-only (get-species-observation (site-id uint) (species-name (string-ascii 50)) (observation-date uint))
  (map-get? species-observations { site-id: site-id, species-name: species-name, observation-date: observation-date })
)

;; Get current baseline coverage
(define-read-only (get-baseline-coverage)
  (var-get baseline-coral-coverage)
)

;; Get total coral sites count
(define-read-only (get-total-coral-sites)
  (- (var-get next-reef-site-id) u1)
)

;; Get total seagrass sites count
(define-read-only (get-total-seagrass-sites)
  (- (var-get next-seagrass-site-id) u1)
)

;; Get total biodiversity records count
(define-read-only (get-total-biodiversity-records)
  (- (var-get next-biodiversity-record-id) u1)
)

;; Calculate ecosystem health score
(define-read-only (calculate-ecosystem-health (coral-health uint) (seagrass-density uint) (biodiversity-index uint))
  (/ (+ coral-health seagrass-density biodiversity-index) u3)
)

;; Check if coral recovery is successful
(define-read-only (is-coral-recovery-successful (site-id uint))
  (match (map-get? coral-reef-sites { site-id: site-id })
    site-data
    (>= (get current-coverage site-data) (/ (* (get baseline-coverage site-data) u80) u100))
    false
  )
)

;; Calculate biodiversity trend
(define-read-only (calculate-biodiversity-trend (current-count uint) (previous-count uint))
  (if (> current-count previous-count)
      "increasing"
      (if (< current-count previous-count)
          "decreasing"
          "stable"))
)

;; title: marine-ecosystem-recovery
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

