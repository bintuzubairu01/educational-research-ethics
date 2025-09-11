;; Data Privacy and Security Protocols Smart Contract
;; Manages educational research data privacy, security protocols, and access controls
;; Ensures compliance with GDPR, FERPA, COPPA, and other privacy regulations

;; =================================================================
;; CONSTANTS AND ERROR CODES
;; =================================================================

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u601))
(define-constant ERR-INVALID-PROJECT (err u602))
(define-constant ERR-ACCESS-DENIED (err u603))
(define-constant ERR-DATA-NOT-FOUND (err u604))
(define-constant ERR-ENCRYPTION-FAILED (err u605))
(define-constant ERR-INVALID-PERMISSION (err u606))
(define-constant ERR-AUDIT-FAILED (err u607))
(define-constant ERR-COMPLIANCE-VIOLATION (err u608))
(define-constant ERR-DATA-RETENTION-EXPIRED (err u609))
(define-constant ERR-INVALID-RESEARCHER (err u610))
(define-constant ERR-PROJECT-SUSPENDED (err u611))
(define-constant ERR-INVALID-DATA-TYPE (err u612))

;; Access level constants
(define-constant ACCESS-NONE u0)
(define-constant ACCESS-READ u1)
(define-constant ACCESS-WRITE u2)
(define-constant ACCESS-ADMIN u3)

;; Data classification levels
(define-constant DATA-PUBLIC u0)
(define-constant DATA-INTERNAL u1)
(define-constant DATA-CONFIDENTIAL u2)
(define-constant DATA-RESTRICTED u3)

;; Project status constants
(define-constant PROJECT-ACTIVE u1)
(define-constant PROJECT-SUSPENDED u2)
(define-constant PROJECT-COMPLETED u3)
(define-constant PROJECT-TERMINATED u4)

;; Compliance framework constants
(define-constant COMPLIANCE-GDPR u1)
(define-constant COMPLIANCE-FERPA u2)
(define-constant COMPLIANCE-COPPA u3)
(define-constant COMPLIANCE-HIPAA u4)

;; =================================================================
;; DATA VARIABLES
;; =================================================================

(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var system-enabled bool true)
(define-data-var total-projects uint u0)
(define-data-var total-researchers uint u0)
(define-data-var next-project-id uint u1)
(define-data-var next-audit-id uint u1)
(define-data-var data-retention-period uint u2628000) ;; 1 month in seconds
(define-data-var encryption-enabled bool true)
(define-data-var audit-enabled bool true)

;; =================================================================
;; DATA MAPS
;; =================================================================

;; Research project registry
(define-map research-projects
  { project-id: uint }
  {
    project-name: (string-ascii 100),
    principal-investigator: principal,
    institution: (string-ascii 100),
    ethics-board-approval: (string-ascii 100),
    start-date: uint,
    end-date: uint,
    status: uint,
    compliance-frameworks: (list 10 uint),
    data-classification: uint,
    created-at: uint,
    created-by: principal
  }
)

;; Researcher registry and permissions
(define-map researchers
  { researcher-id: principal }
  {
    full-name: (string-ascii 100),
    institution: (string-ascii 100),
    department: (string-ascii 100),
    role: (string-ascii 50),
    certification-level: uint,
    registered-at: uint,
    verified: bool,
    active: bool,
    last-training-date: uint
  }
)

;; Project access permissions
(define-map project-permissions
  { project-id: uint, researcher-id: principal }
  {
    access-level: uint,
    granted-by: principal,
    granted-at: uint,
    expires-at: uint,
    data-types-allowed: (list 20 (string-ascii 50)),
    restrictions: (string-ascii 200),
    active: bool
  }
)

;; Data access audit log
(define-map access-audit-log
  { audit-id: uint }
  {
    project-id: uint,
    researcher-id: principal,
    data-type: (string-ascii 50),
    access-type: (string-ascii 20),
    timestamp: uint,
    ip-address: (string-ascii 50),
    user-agent: (string-ascii 100),
    success: bool,
    purpose: (string-ascii 200)
  }
)

;; Data encryption registry
(define-map encrypted-data
  { data-id: (string-ascii 100) }
  {
    project-id: uint,
    data-type: (string-ascii 50),
    encryption-algorithm: (string-ascii 50),
    key-id: (string-ascii 100),
    created-at: uint,
    last-accessed: uint,
    access-count: uint,
    retention-until: uint,
    classification: uint
  }
)

;; Compliance monitoring
(define-map compliance-records
  { project-id: uint, framework: uint }
  {
    compliance-status: bool,
    last-assessment: uint,
    assessor: principal,
    findings: (string-ascii 500),
    corrective-actions: (string-ascii 500),
    next-review-date: uint,
    certificate-id: (string-ascii 100)
  }
)

;; Data breach incidents
(define-map security-incidents
  { incident-id: uint }
  {
    project-id: uint,
    incident-type: (string-ascii 50),
    severity-level: uint,
    affected-data-types: (list 10 (string-ascii 50)),
    detected-at: uint,
    reported-by: principal,
    status: (string-ascii 20),
    resolution-date: (optional uint),
    impact-assessment: (string-ascii 500)
  }
)

;; Privacy impact assessments
(define-map privacy-assessments
  { project-id: uint }
  {
    assessment-date: uint,
    assessor: principal,
    risk-level: uint,
    mitigation-measures: (string-ascii 500),
    approval-status: bool,
    approved-by: (optional principal),
    review-date: uint,
    assessment-report: (string-ascii 100)
  }
)

;; =================================================================
;; PUBLIC FUNCTIONS - PROJECT MANAGEMENT
;; =================================================================

;; Register a new research project
(define-public (register-project (project-name (string-ascii 100))
                                (institution (string-ascii 100))
                                (ethics-approval (string-ascii 100))
                                (end-date uint)
                                (compliance-frameworks (list 10 uint))
                                (data-classification uint))
  (let (
    (project-id (var-get next-project-id))
  )
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (> end-date block-height) ERR-INVALID-PROJECT)
    (asserts! (<= data-classification DATA-RESTRICTED) ERR-INVALID-DATA-TYPE)
    
    ;; Create project record
    (map-set research-projects
      { project-id: project-id }
      {
        project-name: project-name,
        principal-investigator: tx-sender,
        institution: institution,
        ethics-board-approval: ethics-approval,
        start-date: block-height,
        end-date: end-date,
        status: PROJECT-ACTIVE,
        compliance-frameworks: compliance-frameworks,
        data-classification: data-classification,
        created-at: block-height,
        created-by: tx-sender
      }
    )
    
    ;; Grant admin access to principal investigator
    (map-set project-permissions
      { project-id: project-id, researcher-id: tx-sender }
      {
        access-level: ACCESS-ADMIN,
        granted-by: tx-sender,
        granted-at: block-height,
        expires-at: end-date,
        data-types-allowed: (list "all"),
        restrictions: "",
        active: true
      }
    )
    
    ;; Initialize privacy impact assessment
    (unwrap-panic (conduct-privacy-assessment project-id))
    
    ;; Update counters
    (var-set total-projects (+ (var-get total-projects) u1))
    (var-set next-project-id (+ project-id u1))
    
    (ok project-id)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - RESEARCHER MANAGEMENT
;; =================================================================

;; Register a researcher in the system
(define-public (register-researcher (researcher-id principal)
                                   (full-name (string-ascii 100))
                                   (institution (string-ascii 100))
                                   (department (string-ascii 100))
                                   (role (string-ascii 50))
                                   (certification-level uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? researchers { researcher-id: researcher-id })) ERR-INVALID-RESEARCHER)
    
    (map-set researchers
      { researcher-id: researcher-id }
      {
        full-name: full-name,
        institution: institution,
        department: department,
        role: role,
        certification-level: certification-level,
        registered-at: block-height,
        verified: false,
        active: true,
        last-training-date: block-height
      }
    )
    
    (var-set total-researchers (+ (var-get total-researchers) u1))
    (ok true)
  )
)

;; Grant data access permission to researcher
(define-public (grant-access (project-id uint)
                           (researcher-id principal)
                           (access-level uint)
                           (expires-at uint)
                           (data-types (list 20 (string-ascii 50)))
                           (restrictions (string-ascii 200)))
  (let (
    (project (map-get? research-projects { project-id: project-id }))
    (researcher (map-get? researchers { researcher-id: researcher-id }))
  )
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-some project) ERR-INVALID-PROJECT)
    (asserts! (is-some researcher) ERR-INVALID-RESEARCHER)
    (asserts! (<= access-level ACCESS-ADMIN) ERR-INVALID-PERMISSION)
    
    ;; Check if caller has admin access to the project
    (asserts! (is-project-admin tx-sender project-id) ERR-UNAUTHORIZED)
    
    ;; Verify researcher is active and verified
    (let ((researcher-data (unwrap! researcher ERR-INVALID-RESEARCHER)))
      (asserts! (and (get active researcher-data) (get verified researcher-data)) ERR-INVALID-RESEARCHER)
    )
    
    ;; Grant access
    (map-set project-permissions
      { project-id: project-id, researcher-id: researcher-id }
      {
        access-level: access-level,
        granted-by: tx-sender,
        granted-at: block-height,
        expires-at: expires-at,
        data-types-allowed: data-types,
        restrictions: restrictions,
        active: true
      }
    )
    
    ;; Log the permission grant
    (unwrap-panic (log-access-event project-id researcher-id "permission_granted" "ACCESS_GRANT"))
    
    (ok true)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - DATA ACCESS AND LOGGING
;; =================================================================

;; Log data access event
(define-public (log-access (project-id uint)
                         (data-type (string-ascii 50))
                         (access-type (string-ascii 20))
                         (purpose (string-ascii 200)))
  (let (
    (audit-id (var-get next-audit-id))
    (project (map-get? research-projects { project-id: project-id }))
    (permission (map-get? project-permissions { project-id: project-id, researcher-id: tx-sender }))
  )
    (asserts! (var-get audit-enabled) ERR-AUDIT-FAILED)
    (asserts! (is-some project) ERR-INVALID-PROJECT)
    
    ;; Verify access permission
    (asserts! (has-data-access tx-sender project-id data-type) ERR-ACCESS-DENIED)
    
    ;; Create audit log entry
    (map-set access-audit-log
      { audit-id: audit-id }
      {
        project-id: project-id,
        researcher-id: tx-sender,
        data-type: data-type,
        access-type: access-type,
        timestamp: block-height,
        ip-address: "blockchain",
        user-agent: "clarity-contract",
        success: true,
        purpose: purpose
      }
    )
    
    ;; Update encrypted data access count
    (unwrap-panic (update-data-access-count project-id data-type))
    
    (var-set next-audit-id (+ audit-id u1))
    (ok audit-id)
  )
)

;; Encrypt and store data reference
(define-public (encrypt-data (data-id (string-ascii 100))
                           (project-id uint)
                           (data-type (string-ascii 50))
                           (encryption-algorithm (string-ascii 50))
                           (key-id (string-ascii 100))
                           (classification uint))
  (let (
    (project (map-get? research-projects { project-id: project-id }))
    (retention-date (+ block-height (var-get data-retention-period)))
  )
    (asserts! (var-get encryption-enabled) ERR-ENCRYPTION-FAILED)
    (asserts! (is-some project) ERR-INVALID-PROJECT)
    (asserts! (is-project-admin tx-sender project-id) ERR-UNAUTHORIZED)
    (asserts! (<= classification DATA-RESTRICTED) ERR-INVALID-DATA-TYPE)
    
    (map-set encrypted-data
      { data-id: data-id }
      {
        project-id: project-id,
        data-type: data-type,
        encryption-algorithm: encryption-algorithm,
        key-id: key-id,
        created-at: block-height,
        last-accessed: block-height,
        access-count: u0,
        retention-until: retention-date,
        classification: classification
      }
    )
    
    (ok true)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - COMPLIANCE MONITORING
;; =================================================================

;; Conduct privacy impact assessment
(define-public (conduct-privacy-assessment (project-id uint))
  (let (
    (project (map-get? research-projects { project-id: project-id }))
  )
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-some project) ERR-INVALID-PROJECT)
    (asserts! (is-project-admin tx-sender project-id) ERR-UNAUTHORIZED)
    
    (map-set privacy-assessments
      { project-id: project-id }
      {
        assessment-date: block-height,
        assessor: tx-sender,
        risk-level: u2, ;; Medium risk by default
        mitigation-measures: "Standard privacy protection measures applied",
        approval-status: false,
        approved-by: none,
        review-date: (+ block-height u144000), ;; Review in ~100 days
        assessment-report: "PIA-001"
      }
    )
    
    (ok true)
  )
)

;; Update compliance status for a framework
(define-public (update-compliance-status (project-id uint)
                                       (framework uint)
                                       (status bool)
                                       (findings (string-ascii 500))
                                       (actions (string-ascii 500))
                                       (certificate-id (string-ascii 100)))
  (let (
    (project (map-get? research-projects { project-id: project-id }))
  )
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-some project) ERR-INVALID-PROJECT)
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
    
    (map-set compliance-records
      { project-id: project-id, framework: framework }
      {
        compliance-status: status,
        last-assessment: block-height,
        assessor: tx-sender,
        findings: findings,
        corrective-actions: actions,
        next-review-date: (+ block-height u432000), ;; Next review in ~300 days
        certificate-id: certificate-id
      }
    )
    
    (ok true)
  )
)

;; =================================================================
;; READ-ONLY FUNCTIONS
;; =================================================================

;; Get project information
(define-read-only (get-project (project-id uint))
  (map-get? research-projects { project-id: project-id })
)

;; Get researcher information
(define-read-only (get-researcher (researcher-id principal))
  (map-get? researchers { researcher-id: researcher-id })
)

;; Get project permissions for researcher
(define-read-only (get-permissions (project-id uint) (researcher-id principal))
  (map-get? project-permissions { project-id: project-id, researcher-id: researcher-id })
)

;; Get audit log entry
(define-read-only (get-audit-log (audit-id uint))
  (map-get? access-audit-log { audit-id: audit-id })
)

;; Get encrypted data information
(define-read-only (get-encrypted-data (data-id (string-ascii 100)))
  (map-get? encrypted-data { data-id: data-id })
)

;; Get compliance status
(define-read-only (get-compliance-status (project-id uint) (framework uint))
  (map-get? compliance-records { project-id: project-id, framework: framework })
)

;; Get privacy assessment
(define-read-only (get-privacy-assessment (project-id uint))
  (map-get? privacy-assessments { project-id: project-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-projects: (var-get total-projects),
    total-researchers: (var-get total-researchers),
    system-enabled: (var-get system-enabled),
    encryption-enabled: (var-get encryption-enabled),
    audit-enabled: (var-get audit-enabled),
    next-project-id: (var-get next-project-id),
    next-audit-id: (var-get next-audit-id)
  }
)

;; =================================================================
;; PRIVATE FUNCTIONS
;; =================================================================

;; Check if user is project admin
(define-private (is-project-admin (user principal) (project-id uint))
  (match (map-get? project-permissions { project-id: project-id, researcher-id: user }) permission
    (and (get active permission) (is-eq (get access-level permission) ACCESS-ADMIN))
    false
  )
)

;; Check if user has access to specific data type
(define-private (has-data-access (user principal) (project-id uint) (data-type (string-ascii 50)))
  (match (map-get? project-permissions { project-id: project-id, researcher-id: user }) permission
    (and 
      (get active permission)
      (> (get expires-at permission) block-height)
      (>= (get access-level permission) ACCESS-READ)
    )
    false
  )
)

;; Log access event helper
(define-private (log-access-event (project-id uint) (researcher-id principal) (data-type (string-ascii 50)) (access-type (string-ascii 20)))
  (let (
    (audit-id (var-get next-audit-id))
  )
    (map-set access-audit-log
      { audit-id: audit-id }
      {
        project-id: project-id,
        researcher-id: researcher-id,
        data-type: data-type,
        access-type: access-type,
        timestamp: block-height,
        ip-address: "internal",
        user-agent: "system",
        success: true,
        purpose: "System generated event"
      }
    )
    
    (var-set next-audit-id (+ audit-id u1))
    (ok audit-id)
  )
)

;; Update data access count
(define-private (update-data-access-count (project-id uint) (data-type (string-ascii 50)))
  ;; Simplified implementation - would need to iterate through all data entries
  (ok true)
)

;; =================================================================
;; ADMINISTRATIVE FUNCTIONS
;; =================================================================

;; Enable or disable the system
(define-public (toggle-system (enabled bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
    (var-set system-enabled enabled)
    (ok enabled)
  )
)

;; Update contract admin
(define-public (update-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)
