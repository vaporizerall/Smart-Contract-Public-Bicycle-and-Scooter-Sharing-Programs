;; Parking and Storage Coordination Contract
;; Manages designated parking areas for shared mobility devices

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-ZONE-NOT-FOUND (err u401))
(define-constant ERR-ZONE-FULL (err u402))
(define-constant ERR-INVALID-INPUT (err u403))
(define-constant ERR-VEHICLE-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-PARKED (err u405))
(define-constant ERR-NOT-PARKED (err u406))

;; Data Variables
(define-data-var next-zone-id uint u1)
(define-data-var next-parking-id uint u1)
(define-data-var parking-fee-per-hour uint u100)

;; Data Maps
(define-map parking-zones uint {
  name: (string-ascii 50),
  location: (string-ascii 100),
  zone-type: (string-ascii 20),
  capacity: uint,
  current-occupancy: uint,
  hourly-rate: uint,
  allowed-vehicles: (string-ascii 50),
  operating-hours: (string-ascii 20),
  active: bool,
  manager: principal
})

(define-map parked-vehicles uint {
  vehicle-id: (string-ascii 50),
  vehicle-type: (string-ascii 20),
  zone-id: uint,
  user: principal,
  park-time: uint,
  estimated-departure: (optional uint),
  fee-paid: uint,
  active: bool
})

(define-map vehicle-parking-status (string-ascii 50) uint)
(define-map zone-managers principal bool)

(define-map parking-violations uint {
  vehicle-id: (string-ascii 50),
  zone-id: uint,
  violation-type: (string-ascii 30),
  reported-time: uint,
  penalty: uint,
  resolved: bool
})

(define-data-var next-violation-id uint u1)

;; Authorization Functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER))

(define-private (is-zone-manager)
  (default-to false (map-get? zone-managers tx-sender)))

(define-private (is-authorized)
  (or (is-owner) (is-zone-manager)))

;; Zone Management Functions
(define-public (create-parking-zone (name (string-ascii 50)) (location (string-ascii 100)) (zone-type (string-ascii 20)) (capacity uint) (hourly-rate uint) (allowed-vehicles (string-ascii 50)) (operating-hours (string-ascii 20)) (manager principal))
  (let ((zone-id (var-get next-zone-id)))
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> capacity u0) ERR-INVALID-INPUT)
    (map-set parking-zones zone-id {
      name: name,
      location: location,
      zone-type: zone-type,
      capacity: capacity,
      current-occupancy: u0,
      hourly-rate: hourly-rate,
      allowed-vehicles: allowed-vehicles,
      operating-hours: operating-hours,
      active: true,
      manager: manager
    })
    (var-set next-zone-id (+ zone-id u1))
    (ok zone-id)))

(define-public (update-zone-capacity (zone-id uint) (new-capacity uint))
  (let ((zone (unwrap! (map-get? parking-zones zone-id) ERR-ZONE-NOT-FOUND)))
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (>= new-capacity (get current-occupancy zone)) ERR-INVALID-INPUT)
    (map-set parking-zones zone-id (merge zone { capacity: new-capacity }))
    (ok true)))

(define-public (update-zone-rate (zone-id uint) (new-rate uint))
  (let ((zone (unwrap! (map-get? parking-zones zone-id) ERR-ZONE-NOT-FOUND)))
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (map-set parking-zones zone-id (merge zone { hourly-rate: new-rate }))
    (ok true)))

(define-public (deactivate-zone (zone-id uint))
  (let ((zone (unwrap! (map-get? parking-zones zone-id) ERR-ZONE-NOT-FOUND)))
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get current-occupancy zone) u0) ERR-INVALID-INPUT)
    (map-set parking-zones zone-id (merge zone { active: false }))
    (ok true)))

;; Parking Functions
(define-public (park-vehicle (vehicle-id (string-ascii 50)) (vehicle-type (string-ascii 20)) (zone-id uint) (estimated-hours uint))
  (let ((zone (unwrap! (map-get? parking-zones zone-id) ERR-ZONE-NOT-FOUND))
        (parking-id (var-get next-parking-id))
        (existing-parking (map-get? vehicle-parking-status vehicle-id)))
    (asserts! (is-none existing-parking) ERR-ALREADY-PARKED)
    (asserts! (get active zone) ERR-INVALID-INPUT)
    (asserts! (< (get current-occupancy zone) (get capacity zone)) ERR-ZONE-FULL)
    (asserts! (> (len vehicle-id) u0) ERR-INVALID-INPUT)
    (asserts! (> estimated-hours u0) ERR-INVALID-INPUT)
    (let ((estimated-fee (* (get hourly-rate zone) estimated-hours))
          (estimated-departure (+ block-height (* estimated-hours u144)))) ;; ~1 hour = 144 blocks
      (map-set parked-vehicles parking-id {
        vehicle-id: vehicle-id,
        vehicle-type: vehicle-type,
        zone-id: zone-id,
        user: tx-sender,
        park-time: block-height,
        estimated-departure: (some estimated-departure),
        fee-paid: estimated-fee,
        active: true
      })
      (map-set vehicle-parking-status vehicle-id parking-id)
      (map-set parking-zones zone-id (merge zone {
        current-occupancy: (+ (get current-occupancy zone) u1)
      }))
      (var-set next-parking-id (+ parking-id u1))
      (ok parking-id))))

(define-public (unpark-vehicle (vehicle-id (string-ascii 50)))
  (let ((parking-id (unwrap! (map-get? vehicle-parking-status vehicle-id) ERR-NOT-PARKED))
        (parking (unwrap! (map-get? parked-vehicles parking-id) ERR-VEHICLE-NOT-FOUND))
        (zone (unwrap! (map-get? parking-zones (get zone-id parking)) ERR-ZONE-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get user parking)) (is-authorized)) ERR-NOT-AUTHORIZED)
    (asserts! (get active parking) ERR-NOT-PARKED)
    (let ((actual-duration (- block-height (get park-time parking)))
          (actual-hours (/ actual-duration u144))
          (actual-fee (* (get hourly-rate zone) actual-hours)))
      (map-set parked-vehicles parking-id (merge parking { active: false }))
      (map-delete vehicle-parking-status vehicle-id)
      (map-set parking-zones (get zone-id parking) (merge zone {
        current-occupancy: (- (get current-occupancy zone) u1)
      }))
      (ok actual-fee))))

;; Violation Management
(define-public (report-parking-violation (vehicle-id (string-ascii 50)) (zone-id uint) (violation-type (string-ascii 30)) (penalty uint))
  (let ((violation-id (var-get next-violation-id)))
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (> (len vehicle-id) u0) ERR-INVALID-INPUT)
    (asserts! (> penalty u0) ERR-INVALID-INPUT)
    (map-set parking-violations violation-id {
      vehicle-id: vehicle-id,
      zone-id: zone-id,
      violation-type: violation-type,
      reported-time: block-height,
      penalty: penalty,
      resolved: false
    })
    (var-set next-violation-id (+ violation-id u1))
    (ok violation-id)))

(define-public (resolve-violation (violation-id uint))
  (let ((violation (unwrap! (map-get? parking-violations violation-id) ERR-INVALID-INPUT)))
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (not (get resolved violation)) ERR-INVALID-INPUT)
    (map-set parking-violations violation-id (merge violation { resolved: true }))
    (ok true)))

;; Zone Manager Functions
(define-public (add-zone-manager (manager principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (map-set zone-managers manager true)
    (ok true)))

(define-public (remove-zone-manager (manager principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (map-delete zone-managers manager)
    (ok true)))

;; Configuration Functions
(define-public (set-parking-fee (fee uint))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (var-set parking-fee-per-hour fee)
    (ok true)))

;; Analytics Functions
(define-read-only (get-zone-utilization (zone-id uint))
  (match (map-get? parking-zones zone-id)
    zone (ok (/ (* (get current-occupancy zone) u100) (get capacity zone)))
    ERR-ZONE-NOT-FOUND))

(define-read-only (is-zone-available (zone-id uint))
  (match (map-get? parking-zones zone-id)
    zone (< (get current-occupancy zone) (get capacity zone))
    false))

;; Read-only Functions
(define-read-only (get-parking-zone (zone-id uint))
  (map-get? parking-zones zone-id))

(define-read-only (get-parked-vehicle (parking-id uint))
  (map-get? parked-vehicles parking-id))

(define-read-only (get-vehicle-parking (vehicle-id (string-ascii 50)))
  (match (map-get? vehicle-parking-status vehicle-id)
    parking-id (map-get? parked-vehicles parking-id)
    none))

(define-read-only (get-parking-violation (violation-id uint))
  (map-get? parking-violations violation-id))

(define-read-only (is-zone-manager-check (manager principal))
  (default-to false (map-get? zone-managers manager)))

(define-read-only (get-parking-fee)
  (var-get parking-fee-per-hour))
