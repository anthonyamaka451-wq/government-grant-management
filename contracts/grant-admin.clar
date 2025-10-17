(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_APPLICATION_NOT_FOUND (err u101))
(define-constant ERR_INVALID_DATA (err u102))
(define-constant ERR_GRANT_PROGRAM_NOT_FOUND (err u103))
(define-constant ERR_INVALID_STATUS (err u104))

(define-map grant-programs
  { program-id: uint }
  {
    program-name: (string-ascii 100),
    total-budget: uint,
    allocated-funds: uint,
    application-deadline: uint,
    administrator: principal,
    status: (string-ascii 20),
    creation-date: uint
  }
)

(define-map grant-applications
  { application-id: uint }
  {
    program-id: uint,
    applicant: principal,
    organization: (string-ascii 100),
    requested-amount: uint,
    project-description: (string-ascii 300),
    submission-date: uint,
    status: (string-ascii 20),
    reviewer: (optional principal),
    award-amount: uint
  }
)

(define-map compliance-reports
  { application-id: uint, report-id: uint }
  {
    reporting-period: (string-ascii 50),
    milestone-status: (string-ascii 20),
    funds-utilization: uint,
    outcomes-achieved: (string-ascii 200),
    compliance-score: uint,
    submission-date: uint
  }
)

(define-data-var next-program-id uint u1)
(define-data-var next-application-id uint u1)

(define-public (create-grant-program
  (program-name (string-ascii 100))
  (total-budget uint))
  (let ((program-id (var-get next-program-id)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> total-budget u0) ERR_INVALID_DATA)
    (map-set grant-programs
      { program-id: program-id }
      {
        program-name: program-name,
        total-budget: total-budget,
        allocated-funds: u0,
        application-deadline: (+ stacks-block-height u2160),
        administrator: tx-sender,
        status: "active",
        creation-date: stacks-block-height
      })
    (var-set next-program-id (+ program-id u1))
    (ok program-id)))

(define-public (submit-application
  (program-id uint)
  (application-data { organization: (string-ascii 100), requested-amount: uint, project-description: (string-ascii 300) }))
  (let 
    ((program (unwrap! (map-get? grant-programs { program-id: program-id }) ERR_GRANT_PROGRAM_NOT_FOUND))
     (application-id (var-get next-application-id)))
    (asserts! (> (get requested-amount application-data) u0) ERR_INVALID_DATA)
    (asserts! (<= stacks-block-height (get application-deadline program)) ERR_INVALID_DATA)
    (map-set grant-applications
      { application-id: application-id }
      {
        program-id: program-id,
        applicant: tx-sender,
        organization: (get organization application-data),
        requested-amount: (get requested-amount application-data),
        project-description: (get project-description application-data),
        submission-date: stacks-block-height,
        status: "submitted",
        reviewer: none,
        award-amount: u0
      })
    (var-set next-application-id (+ application-id u1))
    (ok application-id)))

(define-public (approve-application
  (application-id uint)
  (award-amount uint))
  (let ((application (unwrap! (map-get? grant-applications { application-id: application-id }) ERR_APPLICATION_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> award-amount u0) ERR_INVALID_DATA)
    (map-set grant-applications
      { application-id: application-id }
      (merge application {
        status: "approved",
        reviewer: (some tx-sender),
        award-amount: award-amount
      }))
    (ok true)))

(define-read-only (get-grant-program (program-id uint))
  (map-get? grant-programs { program-id: program-id }))

(define-read-only (get-grant-application (application-id uint))
  (map-get? grant-applications { application-id: application-id }))

(define-read-only (get-application-status (application-id uint))
  (match (map-get? grant-applications { application-id: application-id })
    application (ok (get status application))
    (err ERR_APPLICATION_NOT_FOUND)))

(define-read-only (get-next-program-id)
  (var-get next-program-id))
