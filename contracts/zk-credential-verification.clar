(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_CREDENTIAL (err u400))
(define-constant ERR_EXPIRED_CREDENTIAL (err u410))
(define-constant ERR_INVALID_PROOF (err u422))
(define-constant ERR_DELEGATION_EXPIRED (err u411))
(define-constant ERR_DELEGATION_REVOKED (err u412))
(define-constant ERR_CREDENTIAL_SUSPENDED (err u413))
(define-constant ERR_CONTRACT_PAUSED (err u414))

(define-map credential-issuers
  { issuer: principal }
  {
    name: (string-ascii 64),
    is-active: bool,
    issued-at: uint
  }
)

(define-map credentials
  { credential-id: (buff 32) }
  {
    issuer: principal,
    subject-hash: (buff 32),
    age-proof-hash: (buff 32),
    eligibility-level: uint,
    expires-at: uint,
    issued-at: uint,
    is-revoked: bool
  }
)

(define-map age-proofs
  { proof-id: (buff 32) }
  {
    credential-id: (buff 32),
    min-age: uint,
    proof-hash: (buff 32),
    verified-at: uint,
    is-valid: bool
  }
)

(define-map eligibility-proofs
  { proof-id: (buff 32) }
  {
    credential-id: (buff 32),
    required-level: uint,
    proof-hash: (buff 32),
    verified-at: uint,
    is-valid: bool
  }
)

(define-map verification-requests
  { request-id: (buff 32) }
  {
    requester: principal,
    credential-id: (buff 32),
    verification-type: (string-ascii 32),
    threshold: uint,
    status: (string-ascii 16),
    created-at: uint,
    verified-at: (optional uint)
  }
)

(define-map credential-delegations
  { delegation-id: (buff 32) }
  {
    credential-owner: principal,
    delegated-to: principal,
    credential-id: (buff 32),
    expires-at: uint,
    is-revoked: bool,
    created-at: uint
  }
)

(define-map suspended-credentials
  { credential-id: (buff 32) }
  {
    suspended-at: uint,
    reason: (string-ascii 64)
  }
)

(define-data-var next-credential-nonce uint u0)
(define-data-var next-proof-nonce uint u0)
(define-data-var next-request-nonce uint u0)
(define-data-var next-delegation-nonce uint u0)

(define-map credential-stats
  { credential-id: (buff 32) }
  {
    verification-count: uint,
    last-verified-at: (optional uint)
  }
)

(define-data-var total-verification-count uint u0)
(define-data-var is-paused bool false)

(define-read-only (get-contract-paused)
  (var-get is-paused)
)

(define-read-only (get-credential-issuer (issuer principal))
  (map-get? credential-issuers { issuer: issuer })
)

(define-read-only (get-credential (credential-id (buff 32)))
  (map-get? credentials { credential-id: credential-id })
)

(define-read-only (get-age-proof (proof-id (buff 32)))
  (map-get? age-proofs { proof-id: proof-id })
)

(define-read-only (get-eligibility-proof (proof-id (buff 32)))
  (map-get? eligibility-proofs { proof-id: proof-id })
)

(define-read-only (get-verification-request (request-id (buff 32)))
  (map-get? verification-requests { request-id: request-id })
)

(define-read-only (get-delegation (delegation-id (buff 32)))
  (map-get? credential-delegations { delegation-id: delegation-id })
)

(define-read-only (generate-delegation-id (owner principal) (delegated-to principal) (nonce uint))
  (sha256 (concat (unwrap-panic (to-consensus-buff? owner)) (concat (unwrap-panic (to-consensus-buff? delegated-to)) (unwrap-panic (to-consensus-buff? nonce)))))
)

(define-read-only (is-delegation-valid (delegation-id (buff 32)))
  (match (map-get? credential-delegations { delegation-id: delegation-id })
    delegation-data
    (and
      (not (get is-revoked delegation-data))
      (< stacks-block-height (get expires-at delegation-data))
    )
    false
  )
)

(define-read-only (is-valid-issuer (issuer principal))
  (match (map-get? credential-issuers { issuer: issuer })
    issuer-data (get is-active issuer-data)
    false
  )
)

(define-read-only (is-credential-suspended (credential-id (buff 32)))
  (is-some (map-get? suspended-credentials { credential-id: credential-id }))
)

(define-read-only (is-credential-expired (credential-id (buff 32)))
  (match (map-get? credentials { credential-id: credential-id })
    credential-data
    (> stacks-block-height (get expires-at credential-data))
    true
  )
)

(define-read-only (generate-credential-id (subject-hash (buff 32)) (nonce uint))
  (sha256 (concat subject-hash (unwrap-panic (to-consensus-buff? nonce))))
)

(define-read-only (generate-proof-id (credential-id (buff 32)) (nonce uint))
  (sha256 (concat credential-id (unwrap-panic (to-consensus-buff? nonce))))
)

(define-read-only (generate-request-id (requester principal) (nonce uint))
  (sha256 (concat (unwrap-panic (to-consensus-buff? requester)) (unwrap-panic (to-consensus-buff? nonce))))
)

(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set is-paused paused)
    (ok paused)
  )
)

(define-public (register-issuer (name (string-ascii 64)))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (let ((issuer tx-sender))
      (asserts! (is-none (map-get? credential-issuers { issuer: issuer })) ERR_ALREADY_EXISTS)
      (map-set credential-issuers
        { issuer: issuer }
        {
          name: name,
          is-active: true,
          issued-at: stacks-block-height
        }
      )
      (ok issuer)
    )
  )
)

(define-public (deactivate-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? credential-issuers { issuer: issuer })
      issuer-data
      (begin
        (map-set credential-issuers
          { issuer: issuer }
          (merge issuer-data { is-active: false })
        )
        (ok true)
      )
      ERR_NOT_FOUND
    )
  )
)

(define-public (issue-credential 
  (subject-hash (buff 32))
  (age-proof-hash (buff 32))
  (eligibility-level uint)
  (validity-period uint))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (let (
      (issuer tx-sender)
      (current-nonce (var-get next-credential-nonce))
      (credential-id (generate-credential-id subject-hash current-nonce))
    )
      (asserts! (is-valid-issuer issuer) ERR_UNAUTHORIZED)
      (asserts! (is-none (map-get? credentials { credential-id: credential-id })) ERR_ALREADY_EXISTS)
      (map-set credentials
        { credential-id: credential-id }
        {
          issuer: issuer,
          subject-hash: subject-hash,
          age-proof-hash: age-proof-hash,
          eligibility-level: eligibility-level,
          expires-at: (+ stacks-block-height validity-period),
          issued-at: stacks-block-height,
          is-revoked: false
        }
      )
      (var-set next-credential-nonce (+ current-nonce u1))
      (ok credential-id)
    )
  )
)

(define-public (suspend-credential (credential-id (buff 32)) (reason (string-ascii 64)))
  (match (map-get? credentials { credential-id: credential-id })
    credential-data
    (begin
      (asserts! (is-eq tx-sender (get issuer credential-data)) ERR_UNAUTHORIZED)
      (asserts! (not (get is-revoked credential-data)) ERR_INVALID_CREDENTIAL)
      (map-set suspended-credentials
        { credential-id: credential-id }
        { suspended-at: stacks-block-height, reason: reason }
      )
      (ok true)
    )
    ERR_NOT_FOUND
  )
)

(define-public (resume-credential (credential-id (buff 32)))
  (match (map-get? credentials { credential-id: credential-id })
    credential-data
    (begin
      (asserts! (is-eq tx-sender (get issuer credential-data)) ERR_UNAUTHORIZED)
      (match (map-get? suspended-credentials { credential-id: credential-id })
        suspended-data
        (begin
          (map-delete suspended-credentials { credential-id: credential-id })
          (ok true)
        )
        ERR_NOT_FOUND
      )
    )
    ERR_NOT_FOUND
  )
)

(define-public (revoke-credential (credential-id (buff 32)))
  (match (map-get? credentials { credential-id: credential-id })
    credential-data
    (begin
      (asserts! (is-eq tx-sender (get issuer credential-data)) ERR_UNAUTHORIZED)
      (map-set credentials
        { credential-id: credential-id }
        (merge credential-data { is-revoked: true })
      )
      (ok true)
    )
    ERR_NOT_FOUND
  )
)

(define-public (renew-credential 
  (credential-id (buff 32))
  (extension-period uint))
  (match (map-get? credentials { credential-id: credential-id })
    credential-data
    (begin
      (asserts! (is-eq tx-sender (get issuer credential-data)) ERR_UNAUTHORIZED)
      (asserts! (not (get is-revoked credential-data)) ERR_INVALID_CREDENTIAL)
      (map-set credentials
        { credential-id: credential-id }
        (merge credential-data { 
          expires-at: (+ (if (> (get expires-at credential-data) stacks-block-height) 
                             (get expires-at credential-data) 
                             stacks-block-height) 
                          extension-period) 
        })
      )
      (ok true)
    )
    ERR_NOT_FOUND
  )
)

(define-public (create-age-proof 
  (credential-id (buff 32))
  (min-age uint)
  (proof-hash (buff 32)))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (let (
      (current-nonce (var-get next-proof-nonce))
      (proof-id (generate-proof-id credential-id current-nonce))
    )
      (match (map-get? credentials { credential-id: credential-id })
        credential-data
        (begin
          (asserts! (not (get is-revoked credential-data)) ERR_INVALID_CREDENTIAL)
          (asserts! (not (is-credential-expired credential-id)) ERR_EXPIRED_CREDENTIAL)
          (asserts! (not (is-credential-suspended credential-id)) ERR_CREDENTIAL_SUSPENDED)
          (asserts! (is-eq (sha256 proof-hash) (get age-proof-hash credential-data)) ERR_INVALID_PROOF)
          (map-set age-proofs
            { proof-id: proof-id }
            {
              credential-id: credential-id,
              min-age: min-age,
              proof-hash: proof-hash,
              verified-at: stacks-block-height,
              is-valid: true
            }
          )
          (var-set next-proof-nonce (+ current-nonce u1))
          (ok proof-id)
        )
        ERR_NOT_FOUND
      )
    )
  )
)

(define-public (create-eligibility-proof 
  (credential-id (buff 32))
  (required-level uint)
  (proof-hash (buff 32)))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (let (
      (current-nonce (var-get next-proof-nonce))
      (proof-id (generate-proof-id credential-id current-nonce))
    )
      (match (map-get? credentials { credential-id: credential-id })
        credential-data
        (begin
          (asserts! (not (get is-revoked credential-data)) ERR_INVALID_CREDENTIAL)
          (asserts! (not (is-credential-expired credential-id)) ERR_EXPIRED_CREDENTIAL)
          (asserts! (not (is-credential-suspended credential-id)) ERR_CREDENTIAL_SUSPENDED)
          (asserts! (>= (get eligibility-level credential-data) required-level) ERR_INVALID_PROOF)
          (map-set eligibility-proofs
            { proof-id: proof-id }
            {
              credential-id: credential-id,
              required-level: required-level,
              proof-hash: proof-hash,
              verified-at: stacks-block-height,
              is-valid: true
            }
          )
          (var-set next-proof-nonce (+ current-nonce u1))
          (ok proof-id)
        )
        ERR_NOT_FOUND
      )
    )
  )
)

(define-public (verify-age-proof 
  (proof-id (buff 32))
  (min-age uint))
  (match (map-get? age-proofs { proof-id: proof-id })
    proof-data
    (let ((credential-id (get credential-id proof-data)))
      (match (map-get? credentials { credential-id: credential-id })
        credential-data
        (begin
          (asserts! (not (get is-revoked credential-data)) ERR_INVALID_CREDENTIAL)
          (asserts! (not (is-credential-expired credential-id)) ERR_EXPIRED_CREDENTIAL)
          (asserts! (not (is-credential-suspended credential-id)) ERR_CREDENTIAL_SUSPENDED)
          (asserts! (get is-valid proof-data) ERR_INVALID_PROOF)
          (asserts! (>= (get min-age proof-data) min-age) ERR_INVALID_PROOF)
          (match (map-get? credential-stats { credential-id: credential-id })
            stats-data
            (map-set credential-stats
              { credential-id: credential-id }
              (merge stats-data {
                verification-count: (+ (get verification-count stats-data) u1),
                last-verified-at: (some stacks-block-height)
              })
            )
            (map-set credential-stats
              { credential-id: credential-id }
              {
                verification-count: u1,
                last-verified-at: (some stacks-block-height)
              }
            )
          )
          (var-set total-verification-count (+ (var-get total-verification-count) u1))
          (ok true)
        )
        ERR_NOT_FOUND
      )
    )
    ERR_NOT_FOUND
  )
)

(define-public (verify-eligibility-proof 
  (proof-id (buff 32))
  (required-level uint))
  (match (map-get? eligibility-proofs { proof-id: proof-id })
    proof-data
    (let ((credential-id (get credential-id proof-data)))
      (match (map-get? credentials { credential-id: credential-id })
        credential-data
        (begin
          (asserts! (not (get is-revoked credential-data)) ERR_INVALID_CREDENTIAL)
          (asserts! (not (is-credential-expired credential-id)) ERR_EXPIRED_CREDENTIAL)
          (asserts! (not (is-credential-suspended credential-id)) ERR_CREDENTIAL_SUSPENDED)
          (asserts! (get is-valid proof-data) ERR_INVALID_PROOF)
          (asserts! (>= (get required-level proof-data) required-level) ERR_INVALID_PROOF)
          (match (map-get? credential-stats { credential-id: credential-id })
            stats-data
            (map-set credential-stats
              { credential-id: credential-id }
              (merge stats-data {
                verification-count: (+ (get verification-count stats-data) u1),
                last-verified-at: (some stacks-block-height)
              })
            )
            (map-set credential-stats
              { credential-id: credential-id }
              {
                verification-count: u1,
                last-verified-at: (some stacks-block-height)
              }
            )
          )
          (var-set total-verification-count (+ (var-get total-verification-count) u1))
          (ok true)
        )
        ERR_NOT_FOUND
      )
    )
    ERR_NOT_FOUND
  )
)

(define-read-only (get-credential-stats (credential-id (buff 32)))
  (map-get? credential-stats { credential-id: credential-id })
)

(define-read-only (get-total-verification-count)
  (var-get total-verification-count)
)

(define-public (reset-credential-stats (credential-id (buff 32)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-delete credential-stats { credential-id: credential-id })
    (ok true)
  )
)

(define-public (request-verification 
  (credential-id (buff 32))
  (verification-type (string-ascii 32))
  (threshold uint))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (let (
      (requester tx-sender)
      (current-nonce (var-get next-request-nonce))
      (request-id (generate-request-id requester current-nonce))
    )
      (asserts! (is-some (map-get? credentials { credential-id: credential-id })) ERR_NOT_FOUND)
      (map-set verification-requests
        { request-id: request-id }
        {
          requester: requester,
          credential-id: credential-id,
          verification-type: verification-type,
          threshold: threshold,
          status: "pending",
          created-at: stacks-block-height,
          verified-at: none
        }
      )
      (var-set next-request-nonce (+ current-nonce u1))
      (ok request-id)
    )
  )
)

(define-public (fulfill-verification-request
  (request-id (buff 32))
  (proof-id (buff 32)))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (match (map-get? verification-requests { request-id: request-id })
      request-data
      (let ((verification-type (get verification-type request-data))
            (threshold (get threshold request-data)))
        (if (is-eq verification-type "age")
          (if (is-ok (verify-age-proof proof-id threshold))
            (begin
              (map-set verification-requests
                { request-id: request-id }
                (merge request-data {
                  status: "verified",
                  verified-at: (some stacks-block-height)
                })
              )
              (ok true)
            )
            (verify-age-proof proof-id threshold)
          )
          (if (is-eq verification-type "eligibility")
            (if (is-ok (verify-eligibility-proof proof-id threshold))
              (begin
                (map-set verification-requests
                  { request-id: request-id }
                  (merge request-data {
                    status: "verified",
                    verified-at: (some stacks-block-height)
                  })
                )
                (ok true)
              )
              (verify-eligibility-proof proof-id threshold)
            )
            ERR_INVALID_CREDENTIAL
          )
        )
      )
      ERR_NOT_FOUND
    )
  )
)

(define-public (delegate-credential
  (credential-id (buff 32))
  (delegated-to principal)
  (delegation-period uint))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (let (
      (owner tx-sender)
      (current-nonce (var-get next-delegation-nonce))
      (delegation-id (generate-delegation-id owner delegated-to current-nonce))
    )
      (asserts! (is-some (map-get? credentials { credential-id: credential-id })) ERR_NOT_FOUND)
      (map-set credential-delegations
        { delegation-id: delegation-id }
        {
          credential-owner: owner,
          delegated-to: delegated-to,
          credential-id: credential-id,
          expires-at: (+ stacks-block-height delegation-period),
          is-revoked: false,
          created-at: stacks-block-height
        }
      )
      (var-set next-delegation-nonce (+ current-nonce u1))
      (ok delegation-id)
    )
  )
)

(define-public (revoke-delegation (delegation-id (buff 32)))
  (match (map-get? credential-delegations { delegation-id: delegation-id })
    delegation-data
    (begin
      (asserts! (is-eq tx-sender (get credential-owner delegation-data)) ERR_UNAUTHORIZED)
      (map-set credential-delegations
        { delegation-id: delegation-id }
        (merge delegation-data { is-revoked: true })
      )
      (ok true)
    )
    ERR_NOT_FOUND
  )
)

(define-public (verify-with-delegation
  (delegation-id (buff 32))
  (proof-id (buff 32))
  (verification-type (string-ascii 32))
  (threshold uint))
  (begin
    (asserts! (not (var-get is-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-delegation-valid delegation-id) ERR_DELEGATION_EXPIRED)
    (match (map-get? credential-delegations { delegation-id: delegation-id })
      delegation-data
      (begin
        (asserts! (is-eq tx-sender (get delegated-to delegation-data)) ERR_UNAUTHORIZED)
        (if (is-eq verification-type "age")
          (verify-age-proof proof-id threshold)
          (if (is-eq verification-type "eligibility")
            (verify-eligibility-proof proof-id threshold)
            ERR_INVALID_CREDENTIAL
          )
        )
      )
      ERR_NOT_FOUND
    )
  )
)