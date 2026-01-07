;; DroneX - Decentralized Drone Delivery Coordination Layer
;; A comprehensive smart contract for managing drone delivery operations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant min-operator-deposit u1000)
(define-constant route-creation-fee u100)
(define-constant package-fee u10)

;; Error codes
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-deposit (err u105))
(define-constant err-zone-full (err u106))
(define-constant err-time-conflict (err u107))
(define-constant err-invalid-certification (err u108))
(define-constant err-route-claimed (err u109))
(define-constant err-route-not-claimed (err u110))
(define-constant err-package-not-assigned (err u111))
(define-constant err-invalid-parameters (err u112))

;; Data structures
(define-map operators
  principal
  {
    certification-level: uint,
    certification-id: (string-ascii 64),
    deposit-amount: uint,
    is-active: bool,
    registration-height: uint,
    total-deliveries: uint,
    failed-deliveries: uint
  }
)

(define-map routes
  uint
  {
    creator: principal,
    start-location: {lat: uint, lon: uint},
    end-location: {lat: uint, lon: uint},
    reward-amount: uint,
    status: (string-ascii 20),
    operator: (optional principal),
    start-time: uint,
    end-time: uint,
    zone-id: uint,
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map packages
  uint
  {
    sender: principal,
    recipient: principal,
    weight: uint,
    value: uint,
    status: (string-ascii 20),
    route-id: (optional uint),
    registered-at: uint,
    delivered-at: (optional uint)
  }
)

(define-map zones
  uint
  {
    name: (string-ascii 50),
    center-location: {lat: uint, lon: uint},
    radius: uint,
    max-capacity: uint,
    min-certification: uint,
    is-active: bool
  }
)

(define-map zone-usage
  {zone-id: uint, time-slot: uint}
  {current-drones: uint}
)

(define-map operator-stats
  principal
  {
    total-routes: uint,
    completed-routes: uint,
    cancelled-routes: uint,
    total-earnings: uint,
    reputation-score: uint
  }
)

;; Data variables
(define-data-var route-nonce uint u0)
(define-data-var package-nonce uint u0)
(define-data-var zone-nonce uint u0)

;; Private functions
(define-private (calculate-reputation (completed uint) (failed uint))
  (if (is-eq (+ completed failed) u0)
    u100
    (/ (* completed u100) (+ completed failed))
  )
)

(define-private (is-zone-available (zone-id uint) (time-slot uint))
  (let (
    (zone (unwrap! (map-get? zones zone-id) false))
    (usage (default-to {current-drones: u0} 
      (map-get? zone-usage {zone-id: zone-id, time-slot: time-slot})))
  )
    (< (get current-drones usage) (get max-capacity zone))
  )
)

(define-private (increment-zone-usage (zone-id uint) (time-slot uint))
  (let (
    (current-usage (default-to {current-drones: u0} 
      (map-get? zone-usage {zone-id: zone-id, time-slot: time-slot})))
  )
    (map-set zone-usage 
      {zone-id: zone-id, time-slot: time-slot}
      {current-drones: (+ (get current-drones current-usage) u1)}
    )
  )
)

(define-private (decrement-zone-usage (zone-id uint) (time-slot uint))
  (let (
    (current-usage (default-to {current-drones: u0} 
      (map-get? zone-usage {zone-id: zone-id, time-slot: time-slot})))
  )
    (if (> (get current-drones current-usage) u0)
      (map-set zone-usage 
        {zone-id: zone-id, time-slot: time-slot}
        {current-drones: (- (get current-drones current-usage) u1)}
      )
      true
    )
  )
)

;; Public functions

;; Register as a drone operator
(define-public (register-operator (cert-level uint) (cert-id (string-ascii 64)) (deposit uint))
  (begin
    (asserts! (>= deposit min-operator-deposit) err-insufficient-deposit)
    (asserts! (is-none (map-get? operators tx-sender)) err-already-exists)
    (asserts! (> cert-level u0) err-invalid-certification)
    
    (try! (stx-transfer? deposit tx-sender (as-contract tx-sender)))
    
    (map-set operators tx-sender {
      certification-level: cert-level,
      certification-id: cert-id,
      deposit-amount: deposit,
      is-active: true,
      registration-height: stacks-block-height,
      total-deliveries: u0,
      failed-deliveries: u0
    })
    
    (map-set operator-stats tx-sender {
      total-routes: u0,
      completed-routes: u0,
      cancelled-routes: u0,
      total-earnings: u0,
      reputation-score: u100
    })
    
    (ok true)
  )
)

;; Create a new delivery route
(define-public (create-route 
  (start {lat: uint, lon: uint})
  (end {lat: uint, lon: uint})
  (reward uint)
  (start-time uint)
  (end-time uint)
  (zone-id uint)
)
  (let (
    (route-id (var-get route-nonce))
    (zone (unwrap! (map-get? zones zone-id) err-not-found))
  )
    (asserts! (> reward u0) err-invalid-parameters)
    (asserts! (< start-time end-time) err-invalid-parameters)
    (asserts! (get is-active zone) err-invalid-status)
    (asserts! (is-zone-available zone-id start-time) err-zone-full)
    
    (try! (stx-transfer? (+ reward route-creation-fee) tx-sender (as-contract tx-sender)))
    
    (map-set routes route-id {
      creator: tx-sender,
      start-location: start,
      end-location: end,
      reward-amount: reward,
      status: "available",
      operator: none,
      start-time: start-time,
      end-time: end-time,
      zone-id: zone-id,
      created-at: stacks-block-height,
      completed-at: none
    })
    
    (var-set route-nonce (+ route-id u1))
    (ok route-id)
  )
)

;; Operator claims a route
(define-public (claim-route (route-id uint))
  (let (
    (route (unwrap! (map-get? routes route-id) err-not-found))
    (operator (unwrap! (map-get? operators tx-sender) err-unauthorized))
    (zone (unwrap! (map-get? zones (get zone-id route)) err-not-found))
    (stats (default-to {total-routes: u0, completed-routes: u0, cancelled-routes: u0, 
      total-earnings: u0, reputation-score: u100} (map-get? operator-stats tx-sender)))
  )
    (asserts! (get is-active operator) err-unauthorized)
    (asserts! (is-eq (get status route) "available") err-route-claimed)
    (asserts! (>= (get certification-level operator) (get min-certification zone)) 
      err-invalid-certification)
    (asserts! (is-zone-available (get zone-id route) (get start-time route)) err-zone-full)
    
    (map-set routes route-id 
      (merge route {status: "claimed", operator: (some tx-sender)})
    )
    
    (increment-zone-usage (get zone-id route) (get start-time route))
    
    (map-set operator-stats tx-sender 
      (merge stats {total-routes: (+ (get total-routes stats) u1)})
    )
    
    (ok true)
  )
)

;; Complete a delivery route
(define-public (complete-route (route-id uint) (proof-hash (buff 32)))
  (let (
    (route (unwrap! (map-get? routes route-id) err-not-found))
    (operator-principal (unwrap! (get operator route) err-route-not-claimed))
    (operator (unwrap! (map-get? operators operator-principal) err-not-found))
    (stats (unwrap! (map-get? operator-stats operator-principal) err-not-found))
  )
    (asserts! (is-eq tx-sender operator-principal) err-unauthorized)
    (asserts! (is-eq (get status route) "claimed") err-invalid-status)
    
    (try! (as-contract (stx-transfer? (get reward-amount route) tx-sender operator-principal)))
    
    (map-set routes route-id 
      (merge route {status: "completed", completed-at: (some stacks-block-height)})
    )
    
    (map-set operators operator-principal
      (merge operator {total-deliveries: (+ (get total-deliveries operator) u1)})
    )
    
    (map-set operator-stats operator-principal {
      total-routes: (get total-routes stats),
      completed-routes: (+ (get completed-routes stats) u1),
      cancelled-routes: (get cancelled-routes stats),
      total-earnings: (+ (get total-earnings stats) (get reward-amount route)),
      reputation-score: (calculate-reputation 
        (+ (get completed-routes stats) u1) 
        (get failed-deliveries operator)
      )
    })
    
    (decrement-zone-usage (get zone-id route) (get start-time route))
    
    (ok true)
  )
)

;; Cancel a route
(define-public (cancel-route (route-id uint))
  (let (
    (route (unwrap! (map-get? routes route-id) err-not-found))
    (is-creator (is-eq tx-sender (get creator route)))
  )
    (asserts! (or is-creator 
      (is-eq tx-sender (default-to tx-sender (get operator route)))) 
      err-unauthorized)
    (asserts! (not (is-eq (get status route) "completed")) err-invalid-status)
    
    (if (is-some (get operator route))
      (begin
        (decrement-zone-usage (get zone-id route) (get start-time route))
        (let (
          (operator-principal (unwrap-panic (get operator route)))
          (operator (unwrap! (map-get? operators operator-principal) err-not-found))
          (stats (unwrap! (map-get? operator-stats operator-principal) err-not-found))
        )
          (map-set operators operator-principal
            (merge operator {failed-deliveries: (+ (get failed-deliveries operator) u1)})
          )
          (map-set operator-stats operator-principal
            (merge stats {cancelled-routes: (+ (get cancelled-routes stats) u1)})
          )
        )
      )
      true
    )
    
    (try! (as-contract (stx-transfer? (get reward-amount route) tx-sender (get creator route))))
    
    (map-set routes route-id 
      (merge route {status: "cancelled"})
    )
    
    (ok true)
  )
)

;; Register a package for delivery
(define-public (register-package (weight uint) (value uint) (recipient principal))
  (let (
    (package-id (var-get package-nonce))
  )
    (asserts! (> weight u0) err-invalid-parameters)
    (asserts! (> value u0) err-invalid-parameters)
    
    (try! (stx-transfer? package-fee tx-sender (as-contract tx-sender)))
    
    (map-set packages package-id {
      sender: tx-sender,
      recipient: recipient,
      weight: weight,
      value: value,
      status: "registered",
      route-id: none,
      registered-at: stacks-block-height,
      delivered-at: none
    })
    
    (var-set package-nonce (+ package-id u1))
    (ok package-id)
  )
)

;; Assign package to a route
(define-public (assign-package-to-route (package-id uint) (route-id uint))
  (let (
    (package (unwrap! (map-get? packages package-id) err-not-found))
    (route (unwrap! (map-get? routes route-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get sender package)) err-unauthorized)
    (asserts! (is-eq (get status package) "registered") err-invalid-status)
    (asserts! (is-eq (get status route) "available") err-invalid-status)
    
    (map-set packages package-id 
      (merge package {status: "assigned", route-id: (some route-id)})
    )
    
    (ok true)
  )
)

;; Mark package as delivered
(define-public (mark-delivered (package-id uint))
  (let (
    (package (unwrap! (map-get? packages package-id) err-not-found))
    (route-id (unwrap! (get route-id package) err-package-not-assigned))
    (route (unwrap! (map-get? routes route-id) err-not-found))
    (operator (unwrap! (get operator route) err-route-not-claimed))
  )
    (asserts! (is-eq tx-sender operator) err-unauthorized)
    (asserts! (is-eq (get status route) "completed") err-invalid-status)
    
    (map-set packages package-id 
      (merge package {status: "delivered", delivered-at: (some stacks-block-height)})
    )
    
    (ok true)
  )
)

;; Create a coordination zone
(define-public (create-zone 
  (name (string-ascii 50))
  (center {lat: uint, lon: uint})
  (radius uint)
  (max-capacity uint)
  (min-cert uint)
)
  (let (
    (zone-id (var-get zone-nonce))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> max-capacity u0) err-invalid-parameters)
    (asserts! (> radius u0) err-invalid-parameters)
    
    (map-set zones zone-id {
      name: name,
      center-location: center,
      radius: radius,
      max-capacity: max-capacity,
      min-certification: min-cert,
      is-active: true
    })
    
    (var-set zone-nonce (+ zone-id u1))
    (ok zone-id)
  )
)

;; Emergency landing protocol
(define-public (emergency-land (route-id uint) (location {lat: uint, lon: uint}))
  (let (
    (route (unwrap! (map-get? routes route-id) err-not-found))
    (operator (unwrap! (get operator route) err-route-not-claimed))
  )
    (asserts! (is-eq tx-sender operator) err-unauthorized)
    (asserts! (is-eq (get status route) "claimed") err-invalid-status)
    
    (map-set routes route-id 
      (merge route {status: "emergency"})
    )
    
    (decrement-zone-usage (get zone-id route) (get start-time route))
    
    (ok true)
  )
)

;; Update operator status (admin function)
(define-public (update-operator-status (operator-principal principal) (active bool))
  (let (
    (operator (unwrap! (map-get? operators operator-principal) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set operators operator-principal 
      (merge operator {is-active: active})
    )
    
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-operator (operator-principal principal))
  (ok (map-get? operators operator-principal))
)

(define-read-only (get-route (route-id uint))
  (ok (map-get? routes route-id))
)

(define-read-only (get-package (package-id uint))
  (ok (map-get? packages package-id))
)

(define-read-only (get-zone (zone-id uint))
  (ok (map-get? zones zone-id))
)

(define-read-only (get-zone-capacity (zone-id uint) (time-slot uint))
  (let (
    (zone (unwrap! (map-get? zones zone-id) err-not-found))
    (usage (default-to {current-drones: u0} 
      (map-get? zone-usage {zone-id: zone-id, time-slot: time-slot})))
  )
    (ok {
      max-capacity: (get max-capacity zone),
      current-usage: (get current-drones usage),
      available: (- (get max-capacity zone) (get current-drones usage))
    })
  )
)

(define-read-only (get-operator-stats (operator-principal principal))
  (ok (map-get? operator-stats operator-principal))
)

(define-read-only (is-route-available (route-id uint))
  (match (map-get? routes route-id)
    route (ok (is-eq (get status route) "available"))
    err-not-found
  )
)

(define-read-only (can-operator-claim (operator-principal principal) (route-id uint))
  (let (
    (route (unwrap! (map-get? routes route-id) err-not-found))
    (operator (unwrap! (map-get? operators operator-principal) err-not-found))
    (zone (unwrap! (map-get? zones (get zone-id route)) err-not-found))
  )
    (ok (and 
      (get is-active operator)
      (is-eq (get status route) "available")
      (>= (get certification-level operator) (get min-certification zone))
      (is-zone-available (get zone-id route) (get start-time route))
    ))
  )
)

;; title: drone-coordination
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

