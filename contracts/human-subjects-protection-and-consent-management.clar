;; Human Subjects Protection and Consent Management Smart Contract
;; Manages consent processes, IRB approvals, and participant rights protection
;; Ensures ethical compliance in educational research involving human subjects

;; =================================================================
;; CONSTANTS AND ERROR CODES
;; =================================================================

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u701))
(define-constant ERR-INVALID-PARTICIPANT (err u702))
(define-constant ERR-CONSENT-NOT-FOUND (err u703))
(define-constant ERR-ALREADY-CONSENTED (err u704))
(define-constant ERR-INVALID-AGE (err u705))
(define-constant ERR-IRB-NOT-APPROVED (err u706))
(define-constant ERR-CONSENT-EXPIRED (err u707))
(define-constant ERR-WITHDRAWAL-FAILED (err u708))
(define-constant ERR-INVALID-PROJECT (err u709))
(define-constant ERR-MINOR-NO-GUARDIAN (err u710))
(define-constant ERR-INVALID-CONSENT-TYPE (err u711))

;; Consent status constants
(define-constant CONSENT-NOT-PROVIDED u0)
(define-constant CONSENT-PROVIDED u1)
(define-constant CONSENT-WITHDRAWN u2)
(define-constant CONSENT-EXPIRED u3)

;; Consent types
(define-constant CONSENT-FULL u1)
(define-constant CONSENT-LIMITED u2)
(define-constant CONSENT-RESEARCH-ONLY u3)
(define-constant CONSENT-DATA-SHARING u4)

;; Age categories
(define-constant AGE-ADULT u18)
(define-constant AGE-MINOR u0)

;; IRB approval status
(define-constant IRB-PENDING u0)
(define-constant IRB-APPROVED u1)
(define-constant IRB-REJECTED u2)
(define-constant IRB-EXPIRED u3)

;; =================================================================
;; DATA VARIABLES
;; =================================================================

(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var system-enabled bool true)
(define-data-var total-participants uint u0)
(define-data-var total-consents uint u0)
(define-data-var consent-validity-period uint u31536000) ;; 1 year
(define-data-var minor-protection-enabled bool true)
(define-data-var next-consent-id uint u1)
(define-data-var next-irb-id uint u1)

;; =================================================================
;; DATA MAPS
;; =================================================================

;; Participant registry
(define-map participants
  { participant-id: principal }
  {
    age: uint,
    guardian: (optional principal),
    registered-at: uint,
    verified: bool,
    active: bool,
    consent-capacity: bool,
    emergency-contact: (string-ascii 100),
    special-considerations: (string-ascii 200)
  }
)

;; Consent records
(define-map consent-records
  { consent-id: uint }
  {
    participant-id: principal,
    project-id: uint,
    consent-type: uint,
    provided-at: uint,
    expires-at: uint,
    status: uint,
    consent-form-version: (string-ascii 50),
    witness: (optional principal),
    digital-signature: (string-ascii 200),
    consent-details: (string-ascii 500)
  }
)

;; IRB approvals
(define-map irb-approvals
  { irb-id: uint }
  {
    project-id: uint,
    irb-board: (string-ascii 100),
    approval-number: (string-ascii 50),
    approved-at: uint,
    expires-at: uint,
    status: uint,
    conditions: (string-ascii 500),
    approved-by: principal,
    review-type: (string-ascii 50)
  }
)

;; Withdrawal records
(define-map withdrawal-records
  { participant-id: principal, project-id: uint }
  {
    withdrawn-at: uint,
    reason: (string-ascii 200),
    data-deletion-requested: bool,
    processed-by: principal,
    effective-date: uint,
    confirmation-sent: bool
  }
)

;; Minor protection records
(define-map minor-protections
  { participant-id: principal }
  {
    guardian-consent: bool,
    guardian-id: principal,
    assent-provided: bool,
    protection-level: uint,
    special-permissions: (list 10 (string-ascii 50)),
    monitoring-required: bool,
    last-check-date: uint
  }
)

;; Compliance audits
(define-map compliance-audits
  { audit-id: uint }
  {
    project-id: uint,
    audit-date: uint,
    auditor: principal,
    findings: (string-ascii 500),
    compliance-score: uint,
    violations: (list 10 (string-ascii 100)),
    recommendations: (string-ascii 500),
    next-audit-date: uint
  }
)

;; =================================================================
;; PUBLIC FUNCTIONS - PARTICIPANT MANAGEMENT
;; =================================================================

;; Register a participant
(define-public (register-participant (participant-id principal)
                                   (age uint)
                                   (guardian (optional principal))
                                   (emergency-contact (string-ascii 100))
                                   (special-considerations (string-ascii 200)))
  (begin
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? participants { participant-id: participant-id })) ERR-INVALID-PARTICIPANT)
    
    ;; Check if minor needs guardian
    (if (< age AGE-ADULT)
      (asserts! (is-some guardian) ERR-MINOR-NO-GUARDIAN)
      true
    )
    
    (map-set participants
      { participant-id: participant-id }
      {
        age: age,
        guardian: guardian,
        registered-at: block-height,
        verified: false,
        active: true,
        consent-capacity: (>= age AGE-ADULT),
        emergency-contact: emergency-contact,
        special-considerations: special-considerations
      }
    )
    
    ;; Set up minor protections if needed
    (if (< age AGE-ADULT)
      (unwrap-panic (setup-minor-protection participant-id (unwrap-panic guardian)))
      true
    )
    
    (var-set total-participants (+ (var-get total-participants) u1))
    (ok true)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - CONSENT MANAGEMENT
;; =================================================================

;; Record participant consent
(define-public (record-consent (participant-id principal)
                             (project-id uint)
                             (consent-type uint)
                             (consent-form-version (string-ascii 50))
                             (witness (optional principal))
                             (digital-signature (string-ascii 200))
                             (consent-details (string-ascii 500)))
  (let (
    (consent-id (var-get next-consent-id))
    (participant (map-get? participants { participant-id: participant-id }))
    (expiration-date (+ block-height (var-get consent-validity-period)))
  )
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-some participant) ERR-INVALID-PARTICIPANT)
    (asserts! (<= consent-type CONSENT-DATA-SHARING) ERR-INVALID-CONSENT-TYPE)
    
    ;; Verify participant can provide consent
    (let ((participant-data (unwrap! participant ERR-INVALID-PARTICIPANT)))
      (asserts! (get consent-capacity participant-data) ERR-INVALID-AGE)
      (asserts! (get active participant-data) ERR-INVALID-PARTICIPANT)
    )
    
    ;; Check for existing consent
    (asserts! (is-none (get-active-consent participant-id project-id)) ERR-ALREADY-CONSENTED)
    
    ;; Record consent
    (map-set consent-records
      { consent-id: consent-id }
      {
        participant-id: participant-id,
        project-id: project-id,
        consent-type: consent-type,
        provided-at: block-height,
        expires-at: expiration-date,
        status: CONSENT-PROVIDED,
        consent-form-version: consent-form-version,
        witness: witness,
        digital-signature: digital-signature,
        consent-details: consent-details
      }
    )
    
    (var-set total-consents (+ (var-get total-consents) u1))
    (var-set next-consent-id (+ consent-id u1))
    
    (ok consent-id)
  )
)

;; Withdraw consent
(define-public (withdraw-consent (participant-id principal)
                               (project-id uint)
                               (reason (string-ascii 200))
                               (delete-data bool))
  (let (
    (participant (map-get? participants { participant-id: participant-id }))
    (existing-consent (get-active-consent participant-id project-id))
  )
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (is-some participant) ERR-INVALID-PARTICIPANT)
    (asserts! (is-some existing-consent) ERR-CONSENT-NOT-FOUND)
    
    ;; Only participant or guardian can withdraw
    (asserts! (or 
               (is-eq tx-sender participant-id)
               (is-guardian tx-sender participant-id)
             ) ERR-UNAUTHORIZED)
    
    ;; Update consent status (simplified implementation)
    ;; Note: This is a simplified version - in production would need proper consent ID tracking
    
    ;; Record withdrawal
    (map-set withdrawal-records
      { participant-id: participant-id, project-id: project-id }
      {
        withdrawn-at: block-height,
        reason: reason,
        data-deletion-requested: delete-data,
        processed-by: tx-sender,
        effective-date: block-height,
        confirmation-sent: false
      }
    )
    
    (ok true)
  )
)

;; =================================================================
;; PUBLIC FUNCTIONS - IRB MANAGEMENT
;; =================================================================

;; Submit IRB approval
(define-public (submit-irb-approval (project-id uint)
                                  (irb-board (string-ascii 100))
                                  (approval-number (string-ascii 50))
                                  (expires-at uint)
                                  (conditions (string-ascii 500))
                                  (review-type (string-ascii 50)))
  (let (
    (irb-id (var-get next-irb-id))
  )
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
    (asserts! (var-get system-enabled) ERR-UNAUTHORIZED)
    (asserts! (> expires-at block-height) ERR-IRB-NOT-APPROVED)
    
    (map-set irb-approvals
      { irb-id: irb-id }
      {
        project-id: project-id,
        irb-board: irb-board,
        approval-number: approval-number,
        approved-at: block-height,
        expires-at: expires-at,
        status: IRB-APPROVED,
        conditions: conditions,
        approved-by: tx-sender,
        review-type: review-type
      }
    )
    
    (var-set next-irb-id (+ irb-id u1))
    (ok irb-id)
  )
)

;; =================================================================
;; READ-ONLY FUNCTIONS
;; =================================================================

;; Get participant information
(define-read-only (get-participant (participant-id principal))
  (map-get? participants { participant-id: participant-id })
)

;; Get consent record
(define-read-only (get-consent-record (consent-id uint))
  (map-get? consent-records { consent-id: consent-id })
)

;; Get IRB approval
(define-read-only (get-irb-approval (irb-id uint))
  (map-get? irb-approvals { irb-id: irb-id })
)

;; Check consent status
(define-read-only (get-consent-status (participant-id principal) (project-id uint))
  ;; Simplified implementation - would need proper consent lookup
  CONSENT-NOT-PROVIDED
)

;; Get withdrawal record
(define-read-only (get-withdrawal-record (participant-id principal) (project-id uint))
  (map-get? withdrawal-records { participant-id: participant-id, project-id: project-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-participants: (var-get total-participants),
    total-consents: (var-get total-consents),
    system-enabled: (var-get system-enabled),
    minor-protection-enabled: (var-get minor-protection-enabled),
    consent-validity-period: (var-get consent-validity-period)
  }
)

;; =================================================================
;; PRIVATE FUNCTIONS
;; =================================================================

;; Get active consent for participant in project
(define-private (get-active-consent (participant-id principal) (project-id uint))
  ;; Simplified implementation - would need to search through consent records
  none
)

;; Check if user is guardian of participant
(define-private (is-guardian (user principal) (participant-id principal))
  (match (map-get? participants { participant-id: participant-id }) participant
    (match (get guardian participant) guardian-id
      (is-eq user guardian-id)
      false
    )
    false
  )
)

;; Setup minor protection
(define-private (setup-minor-protection (participant-id principal) (guardian-id principal))
  (begin
    (map-set minor-protections
      { participant-id: participant-id }
      {
        guardian-consent: false,
        guardian-id: guardian-id,
        assent-provided: false,
        protection-level: u3, ;; High protection
        special-permissions: (list),
        monitoring-required: true,
        last-check-date: block-height
      }
    )
    (ok true)
  )
)

;; =================================================================
;; ADMINISTRATIVE FUNCTIONS
;; =================================================================

;; Toggle system enabled state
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
