;; Tsunami Inundation Mapping Smart Contract
;; Manages water level sensors, debris tracking, and coastal damage assessment

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-sensor (err u101))
(define-constant err-invalid-coordinates (err u102))
(define-constant err-invalid-water-level (err u103))
(define-constant err-sensor-not-found (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-damage-level (err u106))

;; Data Variables
(define-data-var next-sensor-id uint u1)
(define-data-var next-debris-id uint u1)
(define-data-var next-damage-zone-id uint u1)
(define-data-var tsunami-alert-active bool false)

;; Data Maps
(define-map water-level-sensors
  { sensor-id: uint }
  {
    latitude: int,
    longitude: int,
    installation-height: uint,
    current-water-level: uint,
    max-recorded-level: uint,
    last-updated: uint,
    status: (string-ascii 20),
    operator: principal
  }
)

(define-map debris-records
  { debris-id: uint }
  {
    latitude: int,
    longitude: int,
    debris-type: (string-ascii 50),
    size-category: (string-ascii 20),
    density-level: uint,
    detection-time: uint,
    reported-by: principal,
    verified: bool
  }
)

(define-map damage-zones
  { zone-id: uint }
  {
    center-latitude: int,
    center-longitude: int,
    radius-meters: uint,
    damage-level: uint,
    affected-structures: uint,
    assessment-time: uint,
    assessor: principal,
    recovery-status: (string-ascii 30)
  }
)

(define-map sensor-readings
  { sensor-id: uint, timestamp: uint }
  {
    water-level: uint,
    flow-velocity: uint,
    temperature: uint,
    salinity: uint,
    turbidity: uint
  }
)

;; Public Functions

;; Install new water level sensor
(define-public (install-water-sensor (latitude int) (longitude int) (installation-height uint))
  (let
    (
      (sensor-id (var-get next-sensor-id))
    )
    (asserts! (and (>= latitude -9000000) (<= latitude 9000000)) err-invalid-coordinates)
    (asserts! (and (>= longitude -18000000) (<= longitude 18000000)) err-invalid-coordinates)
    (asserts! (> installation-height u0) err-invalid-water-level)
    
    (map-set water-level-sensors
      { sensor-id: sensor-id }
      {
        latitude: latitude,
        longitude: longitude,
        installation-height: installation-height,
        current-water-level: u0,
        max-recorded-level: u0,
        last-updated: stacks-block-height,
        status: "active",
        operator: tx-sender
      }
    )
    
    (var-set next-sensor-id (+ sensor-id u1))
    (ok sensor-id)
  )
)

;; Record water level reading
(define-public (record-water-level (sensor-id uint) (water-level uint) (flow-velocity uint) (temperature uint) (salinity uint) (turbidity uint))
  (let
    (
      (sensor (unwrap! (map-get? water-level-sensors { sensor-id: sensor-id }) err-sensor-not-found))
    )
    (asserts! (<= water-level u10000) err-invalid-water-level) ;; Max 100m water level
    (asserts! (is-eq (get operator sensor) tx-sender) err-owner-only)
    
    ;; Update sensor record
    (map-set water-level-sensors
      { sensor-id: sensor-id }
      (merge sensor {
        current-water-level: water-level,
        max-recorded-level: (if (> water-level (get max-recorded-level sensor))
                              water-level
                              (get max-recorded-level sensor)),
        last-updated: stacks-block-height
      })
    )
    
    ;; Store detailed reading
    (map-set sensor-readings
      { sensor-id: sensor-id, timestamp: stacks-block-height }
      {
        water-level: water-level,
        flow-velocity: flow-velocity,
        temperature: temperature,
        salinity: salinity,
        turbidity: turbidity
      }
    )
    
    ;; Check for tsunami alert conditions
    (if (> water-level u500) ;; 5m threshold
        (var-set tsunami-alert-active true)
        true)
    
    (ok true)
  )
)

;; Track debris location and characteristics
(define-public (track-debris (latitude int) (longitude int) (debris-type (string-ascii 50)) (size-category (string-ascii 20)) (density-level uint))
  (let
    (
      (debris-id (var-get next-debris-id))
    )
    (asserts! (and (>= latitude -9000000) (<= latitude 9000000)) err-invalid-coordinates)
    (asserts! (and (>= longitude -18000000) (<= longitude 18000000)) err-invalid-coordinates)
    (asserts! (<= density-level u10) err-invalid-damage-level)
    
    (map-set debris-records
      { debris-id: debris-id }
      {
        latitude: latitude,
        longitude: longitude,
        debris-type: debris-type,
        size-category: size-category,
        density-level: density-level,
        detection-time: stacks-block-height,
        reported-by: tx-sender,
        verified: false
      }
    )
    
    (var-set next-debris-id (+ debris-id u1))
    (ok debris-id)
  )
)

;; Create damage assessment zone
(define-public (create-damage-zone (center-latitude int) (center-longitude int) (radius-meters uint) (damage-level uint) (affected-structures uint))
  (let
    (
      (zone-id (var-get next-damage-zone-id))
    )
    (asserts! (and (>= center-latitude -9000000) (<= center-latitude 9000000)) err-invalid-coordinates)
    (asserts! (and (>= center-longitude -18000000) (<= center-longitude 18000000)) err-invalid-coordinates)
    (asserts! (and (>= damage-level u1) (<= damage-level u5)) err-invalid-damage-level)
    
    (map-set damage-zones
      { zone-id: zone-id }
      {
        center-latitude: center-latitude,
        center-longitude: center-longitude,
        radius-meters: radius-meters,
        damage-level: damage-level,
        affected-structures: affected-structures,
        assessment-time: stacks-block-height,
        assessor: tx-sender,
        recovery-status: "assessment"
      }
    )
    
    (var-set next-damage-zone-id (+ zone-id u1))
    (ok zone-id)
  )
)

;; Update damage zone recovery status
(define-public (update-recovery-status (zone-id uint) (recovery-status (string-ascii 30)))
  (let
    (
      (zone (unwrap! (map-get? damage-zones { zone-id: zone-id }) err-sensor-not-found))
    )
    (asserts! (is-eq (get assessor zone) tx-sender) err-owner-only)
    
    (map-set damage-zones
      { zone-id: zone-id }
      (merge zone { recovery-status: recovery-status })
    )
    
    (ok true)
  )
)

;; Verify debris report
(define-public (verify-debris (debris-id uint))
  (let
    (
      (debris (unwrap! (map-get? debris-records { debris-id: debris-id }) err-sensor-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set debris-records
      { debris-id: debris-id }
      (merge debris { verified: true })
    )
    
    (ok true)
  )
)

;; Toggle tsunami alert status
(define-public (toggle-tsunami-alert)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set tsunami-alert-active (not (var-get tsunami-alert-active)))
    (ok (var-get tsunami-alert-active))
  )
)

;; Read-only functions

;; Get sensor information
(define-read-only (get-sensor-info (sensor-id uint))
  (map-get? water-level-sensors { sensor-id: sensor-id })
)

;; Get sensor reading
(define-read-only (get-sensor-reading (sensor-id uint) (timestamp uint))
  (map-get? sensor-readings { sensor-id: sensor-id, timestamp: timestamp })
)

;; Get debris record
(define-read-only (get-debris-record (debris-id uint))
  (map-get? debris-records { debris-id: debris-id })
)

;; Get damage zone information
(define-read-only (get-damage-zone (zone-id uint))
  (map-get? damage-zones { zone-id: zone-id })
)

;; Get current tsunami alert status
(define-read-only (get-tsunami-alert-status)
  (var-get tsunami-alert-active)
)

;; Get total sensors count
(define-read-only (get-total-sensors)
  (- (var-get next-sensor-id) u1)
)

;; Get total debris records count
(define-read-only (get-total-debris-records)
  (- (var-get next-debris-id) u1)
)

;; Get total damage zones count
(define-read-only (get-total-damage-zones)
  (- (var-get next-damage-zone-id) u1)
)

;; Check if coordinates are in damage zone
(define-read-only (is-in-damage-zone (latitude int) (longitude int) (zone-id uint))
  (match (map-get? damage-zones { zone-id: zone-id })
    zone-data
    (let
      (
        (lat-diff (if (> latitude (get center-latitude zone-data))
                     (- latitude (get center-latitude zone-data))
                     (- (get center-latitude zone-data) latitude)))
        (lon-diff (if (> longitude (get center-longitude zone-data))
                     (- longitude (get center-longitude zone-data))
                     (- (get center-longitude zone-data) longitude)))
      )
      ;; Simplified distance check (approximate)
      (< (+ lat-diff lon-diff) (to-int (get radius-meters zone-data)))
    )
    false
  )
)

;; title: tsunami-inundation-mapping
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

