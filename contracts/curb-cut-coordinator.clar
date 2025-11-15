;; Municipal Residential Curb Cut Accessibility Installation Coordinator
;; Process installation requests, coordinate construction, ensure ADA compliance, track completion, and improve accessibility

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-priority (err u105))
(define-constant err-invalid-input (err u106))
(define-constant err-not-approved (err u107))
(define-constant err-not-in-progress (err u108))
(define-constant err-already-assigned (err u109))

;; Request status constants
(define-constant status-pending u0)
(define-constant status-approved u1)
(define-constant status-in-progress u2)
(define-constant status-inspection u3)
(define-constant status-completed u4)
(define-constant status-rejected u5)

;; Priority levels
(define-constant priority-low u1)
(define-constant priority-medium u2)
(define-constant priority-high u3)
(define-constant priority-critical u4)

;; Data Variables
(define-data-var request-nonce uint u0)
(define-data-var total-requests uint u0)
(define-data-var completed-requests uint u0)
(define-data-var total-contractors uint u0)

;; Data Maps

;; Installation requests
(define-map installation-requests
  { request-id: uint }
  {
    owner: principal,
    location: (string-ascii 256),
    address: (string-ascii 256),
    description: (string-ascii 512),
    status: uint,
    priority: uint,
    submitted-at: uint,
    approved-at: uint,
    completed-at: uint,
    estimated-cost: uint
  }
)

;; Construction details
(define-map construction-details
  { request-id: uint }
  {
    contractor: (optional principal),
    scheduled-start: uint,
    scheduled-end: uint,
    actual-start: uint,
    actual-end: uint,
    progress-percentage: uint,
    notes: (string-ascii 512)
  }
)

;; ADA compliance records
(define-map compliance-records
  { request-id: uint }
  {
    inspector: (optional principal),
    inspection-date: uint,
    ada-compliant: bool,
    slope-compliant: bool,
    width-compliant: bool,
    surface-compliant: bool,
    findings: (string-ascii 512),
    corrective-actions: (string-ascii 512)
  }
)

;; Contractor registry
(define-map contractors
  { contractor: principal }
  {
    name: (string-ascii 128),
    license-number: (string-ascii 64),
    active: bool,
    total-projects: uint,
    completed-projects: uint,
    rating: uint
  }
)

;; Administrator registry
(define-map administrators
  { admin: principal }
  { active: bool }
)

;; Inspector registry
(define-map inspectors
  { inspector: principal }
  {
    name: (string-ascii 128),
    certification: (string-ascii 128),
    active: bool
  }
)

;; Request assignment tracking
(define-map request-assignments
  { contractor: principal, request-id: uint }
  { assigned: bool }
)

;; Initialize contract owner as administrator
(map-set administrators { admin: contract-owner } { active: true })

;; Private Functions

(define-private (is-administrator (address principal))
  (default-to false (get active (map-get? administrators { admin: address })))
)

(define-private (is-contractor (address principal))
  (default-to false (get active (map-get? contractors { contractor: address })))
)

(define-private (is-inspector (address principal))
  (default-to false (get active (map-get? inspectors { inspector: address })))
)

(define-private (is-request-owner (request-id uint) (address principal))
  (match (map-get? installation-requests { request-id: request-id })
    request (is-eq (get owner request) address)
    false
  )
)

;; Public Functions

;; Administrative Functions

(define-public (add-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrators { admin: admin } { active: true }))
  )
)

(define-public (remove-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrators { admin: admin } { active: false }))
  )
)

(define-public (register-contractor 
  (contractor principal) 
  (name (string-ascii 128)) 
  (license-number (string-ascii 64))
)
  (begin
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len license-number) u0) err-invalid-input)
    (ok (map-set contractors 
      { contractor: contractor }
      {
        name: name,
        license-number: license-number,
        active: true,
        total-projects: u0,
        completed-projects: u0,
        rating: u100
      }
    ))
  )
)

(define-public (register-inspector
  (inspector principal)
  (name (string-ascii 128))
  (certification (string-ascii 128))
)
  (begin
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (> (len name) u0) err-invalid-input)
    (ok (map-set inspectors
      { inspector: inspector }
      {
        name: name,
        certification: certification,
        active: true
      }
    ))
  )
)

;; Request Management

(define-public (submit-request
  (location (string-ascii 256))
  (address (string-ascii 256))
  (description (string-ascii 512))
  (priority uint)
  (estimated-cost uint)
)
  (let
    (
      (request-id (+ (var-get request-nonce) u1))
    )
    (asserts! (> (len location) u0) err-invalid-input)
    (asserts! (> (len address) u0) err-invalid-input)
    (asserts! (and (>= priority priority-low) (<= priority priority-critical)) err-invalid-priority)
    
    (map-set installation-requests
      { request-id: request-id }
      {
        owner: tx-sender,
        location: location,
        address: address,
        description: description,
        status: status-pending,
        priority: priority,
        submitted-at: block-height,
        approved-at: u0,
        completed-at: u0,
        estimated-cost: estimated-cost
      }
    )
    
    (var-set request-nonce request-id)
    (var-set total-requests (+ (var-get total-requests) u1))
    (ok request-id)
  )
)

(define-public (approve-request (request-id uint))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
    )
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request) status-pending) err-invalid-status)
    
    (ok (map-set installation-requests
      { request-id: request-id }
      (merge request { 
        status: status-approved, 
        approved-at: block-height 
      })
    ))
  )
)

(define-public (reject-request (request-id uint))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
    )
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request) status-pending) err-invalid-status)
    
    (ok (map-set installation-requests
      { request-id: request-id }
      (merge request { status: status-rejected })
    ))
  )
)

(define-public (update-request-priority (request-id uint) (new-priority uint))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
    )
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (and (>= new-priority priority-low) (<= new-priority priority-critical)) err-invalid-priority)
    
    (ok (map-set installation-requests
      { request-id: request-id }
      (merge request { priority: new-priority })
    ))
  )
)

;; Construction Coordination

(define-public (assign-contractor (request-id uint) (contractor principal))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
      (contractor-info (unwrap! (map-get? contractors { contractor: contractor }) err-not-found))
    )
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request) status-approved) err-not-approved)
    (asserts! (get active contractor-info) err-unauthorized)
    
    ;; Initialize construction details
    (map-set construction-details
      { request-id: request-id }
      {
        contractor: (some contractor),
        scheduled-start: u0,
        scheduled-end: u0,
        actual-start: u0,
        actual-end: u0,
        progress-percentage: u0,
        notes: ""
      }
    )
    
    ;; Update contractor stats
    (map-set contractors
      { contractor: contractor }
      (merge contractor-info { 
        total-projects: (+ (get total-projects contractor-info) u1) 
      })
    )
    
    ;; Track assignment
    (map-set request-assignments
      { contractor: contractor, request-id: request-id }
      { assigned: true }
    )
    
    (ok true)
  )
)

(define-public (schedule-construction
  (request-id uint)
  (scheduled-start uint)
  (scheduled-end uint)
)
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
      (construction (unwrap! (map-get? construction-details { request-id: request-id }) err-not-found))
    )
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (< scheduled-start scheduled-end) err-invalid-input)
    
    (ok (map-set construction-details
      { request-id: request-id }
      (merge construction {
        scheduled-start: scheduled-start,
        scheduled-end: scheduled-end
      })
    ))
  )
)

(define-public (start-construction (request-id uint))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
      (construction (unwrap! (map-get? construction-details { request-id: request-id }) err-not-found))
      (contractor (unwrap! (get contractor construction) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contractor) (is-administrator tx-sender)) err-unauthorized)
    (asserts! (is-eq (get status request) status-approved) err-invalid-status)
    
    ;; Update construction details
    (map-set construction-details
      { request-id: request-id }
      (merge construction { actual-start: block-height })
    )
    
    ;; Update request status
    (ok (map-set installation-requests
      { request-id: request-id }
      (merge request { status: status-in-progress })
    ))
  )
)

(define-public (update-construction-progress
  (request-id uint)
  (progress-percentage uint)
  (notes (string-ascii 512))
)
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
      (construction (unwrap! (map-get? construction-details { request-id: request-id }) err-not-found))
      (contractor (unwrap! (get contractor construction) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contractor) (is-administrator tx-sender)) err-unauthorized)
    (asserts! (is-eq (get status request) status-in-progress) err-not-in-progress)
    (asserts! (<= progress-percentage u100) err-invalid-input)
    
    (ok (map-set construction-details
      { request-id: request-id }
      (merge construction {
        progress-percentage: progress-percentage,
        notes: notes
      })
    ))
  )
)

(define-public (mark-construction-complete (request-id uint))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
      (construction (unwrap! (map-get? construction-details { request-id: request-id }) err-not-found))
      (contractor (unwrap! (get contractor construction) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contractor) (is-administrator tx-sender)) err-unauthorized)
    (asserts! (is-eq (get status request) status-in-progress) err-invalid-status)
    
    ;; Update construction details
    (map-set construction-details
      { request-id: request-id }
      (merge construction { 
        actual-end: block-height,
        progress-percentage: u100
      })
    )
    
    ;; Update request status to inspection
    (ok (map-set installation-requests
      { request-id: request-id }
      (merge request { status: status-inspection })
    ))
  )
)

;; ADA Compliance Management

(define-public (conduct-inspection
  (request-id uint)
  (ada-compliant bool)
  (slope-compliant bool)
  (width-compliant bool)
  (surface-compliant bool)
  (findings (string-ascii 512))
  (corrective-actions (string-ascii 512))
)
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
    )
    (asserts! (is-inspector tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request) status-inspection) err-invalid-status)
    
    (ok (map-set compliance-records
      { request-id: request-id }
      {
        inspector: (some tx-sender),
        inspection-date: block-height,
        ada-compliant: ada-compliant,
        slope-compliant: slope-compliant,
        width-compliant: width-compliant,
        surface-compliant: surface-compliant,
        findings: findings,
        corrective-actions: corrective-actions
      }
    ))
  )
)

(define-public (approve-completion (request-id uint))
  (let
    (
      (request (unwrap! (map-get? installation-requests { request-id: request-id }) err-not-found))
      (compliance (unwrap! (map-get? compliance-records { request-id: request-id }) err-not-found))
      (construction (unwrap! (map-get? construction-details { request-id: request-id }) err-not-found))
      (contractor (unwrap! (get contractor construction) err-not-found))
      (contractor-info (unwrap! (map-get? contractors { contractor: contractor }) err-not-found))
    )
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (asserts! (is-eq (get status request) status-inspection) err-invalid-status)
    (asserts! (get ada-compliant compliance) err-invalid-status)
    
    ;; Update request status
    (map-set installation-requests
      { request-id: request-id }
      (merge request { 
        status: status-completed,
        completed-at: block-height
      })
    )
    
    ;; Update contractor stats
    (map-set contractors
      { contractor: contractor }
      (merge contractor-info { 
        completed-projects: (+ (get completed-projects contractor-info) u1) 
      })
    )
    
    ;; Update global stats
    (var-set completed-requests (+ (var-get completed-requests) u1))
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-request (request-id uint))
  (map-get? installation-requests { request-id: request-id })
)

(define-read-only (get-construction-details (request-id uint))
  (map-get? construction-details { request-id: request-id })
)

(define-read-only (get-compliance-record (request-id uint))
  (map-get? compliance-records { request-id: request-id })
)

(define-read-only (get-contractor-info (contractor principal))
  (map-get? contractors { contractor: contractor })
)

(define-read-only (get-inspector-info (inspector principal))
  (map-get? inspectors { inspector: inspector })
)

(define-read-only (get-total-requests)
  (var-get total-requests)
)

(define-read-only (get-completed-requests)
  (var-get completed-requests)
)

(define-read-only (get-completion-rate)
  (let
    (
      (total (var-get total-requests))
      (completed (var-get completed-requests))
    )
    (if (> total u0)
      (ok (/ (* completed u100) total))
      (ok u0)
    )
  )
)

(define-read-only (is-admin (address principal))
  (is-administrator address)
)

(define-read-only (check-contractor-assignment (contractor principal) (request-id uint))
  (default-to false (get assigned (map-get? request-assignments { contractor: contractor, request-id: request-id })))
)


;; title: curb-cut-coordinator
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

