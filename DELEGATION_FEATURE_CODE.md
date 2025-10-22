# Credential Delegation Feature - Complete Code Reference

## Error Constants (Added)

```clarity
(define-constant ERR_DELEGATION_EXPIRED (err u411))
(define-constant ERR_DELEGATION_REVOKED (err u412))
```

## Data Map (Added)

```clarity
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
```

## Data Variable (Added)

```clarity
(define-data-var next-delegation-nonce uint u0)
```

## Read-Only Functions (Added)

### get-delegation
```clarity
(define-read-only (get-delegation (delegation-id (buff 32)))
  (map-get? credential-delegations { delegation-id: delegation-id })
)
```

### generate-delegation-id
```clarity
(define-read-only (generate-delegation-id (owner principal) (delegated-to principal) (nonce uint))
  (sha256 (concat (unwrap-panic (to-consensus-buff? owner)) (concat (unwrap-panic (to-consensus-buff? delegated-to)) (unwrap-panic (to-consensus-buff? nonce)))))
)
```

### is-delegation-valid
```clarity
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
```

## Public Functions (Added)

### delegate-credential
```clarity
(define-public (delegate-credential 
  (credential-id (buff 32))
  (delegated-to principal)
  (delegation-period uint))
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
```

### revoke-delegation
```clarity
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
```

### verify-with-delegation
```clarity
(define-public (verify-with-delegation
  (delegation-id (buff 32))
  (proof-id (buff 32))
  (verification-type (string-ascii 32))
  (threshold uint))
  (begin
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
```

## Variable Definitions

All variables are clearly defined before use:

- `owner`: tx-sender (principal) - the credential owner initiating delegation
- `current-nonce`: uint from next-delegation-nonce - ensures unique delegation IDs
- `delegation-id`: (buff 32) - generated unique identifier for the delegation
- `delegation-data`: map entry - retrieved delegation record
- `verification-type`: (string-ascii 32) - type of verification ("age" or "eligibility")
- `threshold`: uint - minimum requirement for verification
- `tx-sender`: principal - caller of the function
- `stacks-block-height`: uint - current block height for expiration calculation

