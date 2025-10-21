;; Data Center Resource Management Platform - Resource Optimizer Contract
;; title: resource-optimizer
;; version: 1.0.0
;; summary: Optimizes server resources and workload distribution with energy efficiency tracking
;; description: This contract manages data center resource allocation, energy consumption monitoring,
;;             cooling system optimization, and performance analytics for maximum efficiency.

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SERVER-NOT-FOUND (err u101))
(define-constant ERR-INVALID-RESOURCE-TYPE (err u102))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u103))
(define-constant ERR-WORKLOAD-NOT-FOUND (err u104))
(define-constant ERR-INVALID-CAPACITY (err u105))
(define-constant ERR-SERVER-OFFLINE (err u106))
(define-constant ERR-COOLING-FAILURE (err u107))

;; Resource type constants
(define-constant RESOURCE-CPU u1)
(define-constant RESOURCE-MEMORY u2)
(define-constant RESOURCE-STORAGE u3)
(define-constant RESOURCE-NETWORK u4)

;; Server status constants
(define-constant STATUS-ONLINE u1)
(define-constant STATUS-OFFLINE u2)
(define-constant STATUS-MAINTENANCE u3)
(define-constant STATUS-OVERLOADED u4)

;; Workload priority constants
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; Energy efficiency thresholds
(define-constant MAX-PUE u130) ;; 1.30 PUE (Power Usage Effectiveness)
(define-constant OPTIMAL-CPU-UTILIZATION u80) ;; 80% target utilization
(define-constant COOLING-ALERT-TEMP u75) ;; 75C alert threshold

;; Data variables
(define-data-var contract-owner principal tx-sender)
(define-data-var next-server-id uint u1)
(define-data-var next-workload-id uint u1)
(define-data-var total-servers uint u0)
(define-data-var total-energy-consumed uint u0) ;; in kWh
(define-data-var optimization-fee uint u500000) ;; 0.5 STX fee
(define-data-var contract-balance uint u0)

;; Server registry
(define-map servers
  { server-id: uint }
  {
    name: (string-ascii 50),
    location: (string-ascii 100),
    cpu-cores: uint,
    memory-gb: uint,
    storage-gb: uint,
    network-bandwidth: uint,
    cpu-utilization: uint, ;; percentage 0-100
    memory-utilization: uint, ;; percentage 0-100
    storage-utilization: uint, ;; percentage 0-100
    power-consumption: uint, ;; watts
    temperature: uint, ;; celsius
    status: uint,
    registered-by: principal,
    registered-at: uint,
    last-updated: uint
  }
)

;; Workload assignments
(define-map workloads
  { workload-id: uint }
  {
    name: (string-ascii 100),
    server-id: uint,
    cpu-required: uint,
    memory-required: uint,
    storage-required: uint,
    network-required: uint,
    priority: uint,
    assigned-by: principal,
    assigned-at: uint,
    estimated-duration: uint, ;; minutes
    status: uint
  }
)

;; Energy consumption tracking
(define-map energy-records
  { server-id: uint, timestamp: uint }
  {
    power-consumption: uint, ;; watts
    pue-rating: uint, ;; multiplied by 100 (e.g., 130 = 1.30)
    renewable-percentage: uint, ;; percentage of renewable energy
    cost-per-kwh: uint, ;; cost in microSTX
    recorded-by: principal
  }
)

;; Performance analytics
(define-map performance-metrics
  { server-id: uint, period: uint }
  {
    avg-cpu-utilization: uint,
    avg-memory-utilization: uint,
    avg-storage-utilization: uint,
    avg-temperature: uint,
    uptime-percentage: uint,
    workloads-completed: uint,
    energy-efficiency-score: uint, ;; 0-100 rating
    calculated-at: uint
  }
)

;; Cooling system management
(define-map cooling-zones
  { zone-id: uint }
  {
    name: (string-ascii 50),
    target-temperature: uint,
    current-temperature: uint,
    cooling-capacity: uint, ;; BTU/hour
    energy-consumption: uint, ;; watts
    efficiency-rating: uint, ;; 0-100
    last-updated: uint
  }
)

;; Authorized operators
(define-map authorized-operators
  { operator: principal }
  { authorized: bool, role: (string-ascii 30) }
)

;; Public function: Register a new server
(define-public (register-server 
                (name (string-ascii 50))
                (location (string-ascii 100))
                (cpu-cores uint)
                (memory-gb uint)
                (storage-gb uint)
                (network-bandwidth uint))
  (let
    (
      (server-id (var-get next-server-id))
    )
    (asserts! (> cpu-cores u0) ERR-INVALID-CAPACITY)
    (asserts! (> memory-gb u0) ERR-INVALID-CAPACITY)
    (asserts! (> storage-gb u0) ERR-INVALID-CAPACITY)
    
    ;; Register server
    (map-set servers
      { server-id: server-id }
      {
        name: name,
        location: location,
        cpu-cores: cpu-cores,
        memory-gb: memory-gb,
        storage-gb: storage-gb,
        network-bandwidth: network-bandwidth,
        cpu-utilization: u0,
        memory-utilization: u0,
        storage-utilization: u0,
        power-consumption: u0,
        temperature: u25, ;; default room temperature
        status: STATUS-ONLINE,
        registered-by: tx-sender,
        registered-at: block-height,
        last-updated: block-height
      }
    )
    
    ;; Update counters
    (var-set next-server-id (+ server-id u1))
    (var-set total-servers (+ (var-get total-servers) u1))
    
    (ok server-id)
  )
)

;; Public function: Allocate resources for a workload
(define-public (allocate-resources 
                (workload-name (string-ascii 100))
                (cpu-required uint)
                (memory-required uint)
                (storage-required uint)
                (network-required uint)
                (priority uint)
                (estimated-duration uint))
  (let
    (
      (workload-id (var-get next-workload-id))
      (best-server (find-optimal-server cpu-required memory-required storage-required))
    )
    
    (asserts! (and (>= priority PRIORITY-LOW) (<= priority PRIORITY-CRITICAL)) ERR-INVALID-RESOURCE-TYPE)
    (asserts! (> best-server u0) ERR-INSUFFICIENT-RESOURCES)
    
    ;; Pay optimization fee
    (try! (stx-transfer? (var-get optimization-fee) tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) (var-get optimization-fee)))
    
    ;; Create workload assignment
    (map-set workloads
      { workload-id: workload-id }
      {
        name: workload-name,
        server-id: best-server,
        cpu-required: cpu-required,
        memory-required: memory-required,
        storage-required: storage-required,
        network-required: network-required,
        priority: priority,
        assigned-by: tx-sender,
        assigned-at: block-height,
        estimated-duration: estimated-duration,
        status: STATUS-ONLINE
      }
    )
    
    ;; Update server utilization
    (try! (update-server-utilization best-server cpu-required memory-required storage-required))
    
    (var-set next-workload-id (+ workload-id u1))
    (ok workload-id)
  )
)

;; Public function: Track energy usage for a server
(define-public (track-energy-usage 
                (server-id uint)
                (power-consumption uint)
                (pue-rating uint)
                (renewable-percentage uint)
                (cost-per-kwh uint))
  (let
    (
      (server-data (unwrap! (map-get? servers { server-id: server-id }) ERR-SERVER-NOT-FOUND))
      (timestamp block-height)
    )
    
    (asserts! (is-eq (get status server-data) STATUS-ONLINE) ERR-SERVER-OFFLINE)
    (asserts! (<= pue-rating MAX-PUE) ERR-INVALID-CAPACITY)
    
    ;; Record energy consumption
    (map-set energy-records
      { server-id: server-id, timestamp: timestamp }
      {
        power-consumption: power-consumption,
        pue-rating: pue-rating,
        renewable-percentage: renewable-percentage,
        cost-per-kwh: cost-per-kwh,
        recorded-by: tx-sender
      }
    )
    
    ;; Update total energy consumed
    (var-set total-energy-consumed (+ (var-get total-energy-consumed) power-consumption))
    
    ;; Update server power consumption
    (map-set servers
      { server-id: server-id }
      (merge server-data { 
        power-consumption: power-consumption,
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Public function: Optimize cooling system
(define-public (optimize-cooling 
                (zone-id uint)
                (target-temperature uint)
                (cooling-capacity uint))
  (let
    (
      (zone-data (map-get? cooling-zones { zone-id: zone-id }))
    )
    
    (asserts! (or (is-eq tx-sender (var-get contract-owner))
                  (is-authorized-operator tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= target-temperature u18) (<= target-temperature u30)) ERR-INVALID-CAPACITY)
    
    ;; Update or create cooling zone
    (map-set cooling-zones
      { zone-id: zone-id }
      {
        name: "Cooling Zone",
        target-temperature: target-temperature,
        current-temperature: (+ target-temperature u2), ;; simulate current temp
        cooling-capacity: cooling-capacity,
        energy-consumption: (/ cooling-capacity u10), ;; estimate energy usage
        efficiency-rating: (calculate-cooling-efficiency target-temperature cooling-capacity),
        last-updated: block-height
      }
    )
    
    (ok true)
  )
)

;; Public function: Generate performance report
(define-public (generate-performance-report 
                (server-id uint)
                (period uint))
  (let
    (
      (server-data (unwrap! (map-get? servers { server-id: server-id }) ERR-SERVER-NOT-FOUND))
      (efficiency-score (calculate-efficiency-score server-id))
    )
    
    ;; Store performance metrics
    (map-set performance-metrics
      { server-id: server-id, period: period }
      {
        avg-cpu-utilization: (get cpu-utilization server-data),
        avg-memory-utilization: (get memory-utilization server-data),
        avg-storage-utilization: (get storage-utilization server-data),
        avg-temperature: (get temperature server-data),
        uptime-percentage: u95, ;; simplified calculation
        workloads-completed: u10, ;; simplified tracking
        energy-efficiency-score: efficiency-score,
        calculated-at: block-height
      }
    )
    
    (ok efficiency-score)
  )
)

;; Public function: Update server status
(define-public (update-server-status 
                (server-id uint)
                (new-status uint)
                (temperature uint))
  (let
    (
      (server-data (unwrap! (map-get? servers { server-id: server-id }) ERR-SERVER-NOT-FOUND))
    )
    
    (asserts! (or (is-eq tx-sender (var-get contract-owner))
                  (is-eq tx-sender (get registered-by server-data))
                  (is-authorized-operator tx-sender)) ERR-NOT-AUTHORIZED)
    
    ;; Check for cooling alerts
    (if (> temperature COOLING-ALERT-TEMP)
      (asserts! false ERR-COOLING-FAILURE)
      true
    )
    
    ;; Update server
    (map-set servers
      { server-id: server-id }
      (merge server-data { 
        status: new-status,
        temperature: temperature,
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Public function: Authorize operators
(define-public (authorize-operator 
                (operator principal)
                (role (string-ascii 30)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    
    (map-set authorized-operators
      { operator: operator }
      { authorized: true, role: role }
    )
    
    (ok true)
  )
)

;; Read-only function: Get server information
(define-read-only (get-server-info (server-id uint))
  (map-get? servers { server-id: server-id })
)

;; Read-only function: Get workload information
(define-read-only (get-workload-info (workload-id uint))
  (map-get? workloads { workload-id: workload-id })
)

;; Read-only function: Get energy record
(define-read-only (get-energy-record (server-id uint) (timestamp uint))
  (map-get? energy-records { server-id: server-id, timestamp: timestamp })
)

;; Read-only function: Get performance metrics
(define-read-only (get-performance-metrics (server-id uint) (period uint))
  (map-get? performance-metrics { server-id: server-id, period: period })
)

;; Read-only function: Get cooling zone info
(define-read-only (get-cooling-zone-info (zone-id uint))
  (map-get? cooling-zones { zone-id: zone-id })
)

;; Read-only function: Check if user is authorized operator
(define-read-only (is-authorized-operator (user principal))
  (default-to false 
    (get authorized (map-get? authorized-operators { operator: user }))
  )
)

;; Read-only function: Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-servers: (var-get total-servers),
    next-server-id: (var-get next-server-id),
    next-workload-id: (var-get next-workload-id),
    total-energy-consumed: (var-get total-energy-consumed),
    contract-balance: (var-get contract-balance),
    optimization-fee: (var-get optimization-fee),
    contract-owner: (var-get contract-owner)
  }
)

;; Read-only function: Calculate data center efficiency metrics
(define-read-only (get-datacenter-efficiency)
  {
    average-pue: u125, ;; simplified calculation
    total-servers: (var-get total-servers),
    total-energy-consumed: (var-get total-energy-consumed),
    efficiency-rating: (if (> (var-get total-servers) u0) 
                        (/ (* (var-get total-energy-consumed) u100) (var-get total-servers))
                        u0)
  }
)

;; Private function: Find optimal server for workload
(define-private (find-optimal-server (cpu-req uint) (memory-req uint) (storage-req uint))
  ;; Simplified algorithm - returns server ID 1 if exists, otherwise 0
  (if (> (var-get total-servers) u0) u1 u0)
)

;; Private function: Update server resource utilization
(define-private (update-server-utilization (server-id uint) (cpu-add uint) (memory-add uint) (storage-add uint))
  (let
    (
      (server-data (unwrap! (map-get? servers { server-id: server-id }) ERR-SERVER-NOT-FOUND))
      (new-cpu-util (if (> (+ (get cpu-utilization server-data) cpu-add) u100) u100 (+ (get cpu-utilization server-data) cpu-add)))
      (new-memory-util (if (> (+ (get memory-utilization server-data) memory-add) u100) u100 (+ (get memory-utilization server-data) memory-add)))
      (new-storage-util (if (> (+ (get storage-utilization server-data) storage-add) u100) u100 (+ (get storage-utilization server-data) storage-add)))
    )
    
    (map-set servers
      { server-id: server-id }
      (merge server-data { 
        cpu-utilization: new-cpu-util,
        memory-utilization: new-memory-util,
        storage-utilization: new-storage-util,
        last-updated: block-height
      })
    )
    
    (ok true)
  )
)

;; Private function: Calculate efficiency score
(define-private (calculate-efficiency-score (server-id uint))
  ;; Simplified efficiency calculation based on utilization and temperature
  (let
    (
      (server-data (default-to 
        { cpu-utilization: u0, memory-utilization: u0, temperature: u50 }
        (map-get? servers { server-id: server-id })))
      (avg-utilization (/ (+ (get cpu-utilization server-data) (get memory-utilization server-data)) u2))
      (temp-penalty (if (> (get temperature server-data) u40) u10 u0))
    )
    
    (if (> avg-utilization temp-penalty)
      (- avg-utilization temp-penalty)
      u0)
  )
)

;; Private function: Calculate cooling efficiency
(define-private (calculate-cooling-efficiency (target-temp uint) (capacity uint))
  ;; Simplified cooling efficiency calculation
  (let
    (
      (temp-factor (if (and (>= target-temp u20) (<= target-temp u25)) u90 u70))
      (capacity-factor (if (> capacity u10000) u85 u75))
    )
    
    (/ (+ temp-factor capacity-factor) u2)
  )
)
