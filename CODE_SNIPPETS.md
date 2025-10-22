# Credential Delegation System - Code Snippets

## Complete Implementation Code

### 1. Error Constants

```clarity
(define-constant ERR_DELEGATION_EXPIRED (err u411))
(define-constant ERR_DELEGATION_REVOKED (err u412))
```

### 2. Data Map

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

### 3. Data Variable

```clarity
(define-data-var next-delegation-nonce uint u0)
```

### 4. Read-Only: get-delegation

```clarity
(define-read-only (get-delegation (delegation-id (buff 32)))
  (map-get? credential-delegations { delegation-id: delegation-id })
)
```

### 5. Read-Only: generate-delegation-id

```clarity
(define-read-only (generate-delegation-id (owner principal) (delegated-to principal) (nonce uint))
  (sha256 (concat (unwrap-panic (to-consensus-buff? owner)) (concat (unwrap-panic (to-consensus-buff? delegated-to)) (unwrap-panic (to-consensus-buff? nonce)))))
)
```

### 6. Read-Only: is-delegation-valid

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

### 7. Public: delegate-credential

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

### 8. Public: revoke-delegation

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

### 9. Public: verify-with-delegation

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

## Variable Definitions Reference

| Variable | Type | Definition | Usage |
|----------|------|-----------|-------|
| `owner` | principal | `tx-sender` | Credential owner initiating delegation |
| `current-nonce` | uint | `(var-get next-delegation-nonce)` | Ensures unique delegation IDs |
| `delegation-id` | (buff 32) | `(generate-delegation-id owner delegated-to current-nonce)` | Unique delegation identifier |
| `delegation-data` | map entry | Retrieved from `credential-delegations` | Delegation record |
| `verification-type` | (string-ascii 32) | Function parameter | Type of verification ("age" or "eligibility") |
| `threshold` | uint | Function parameter | Minimum requirement for verification |
| `tx-sender` | principal | Built-in | Current transaction sender |
| `stacks-block-height` | uint | Built-in | Current block height |

## Integration Points

### With Existing Functions

```clarity
verify-with-delegation calls:
├─ verify-age-proof(proof-id, threshold)
└─ verify-eligibility-proof(proof-id, threshold)
```

### Error Handling

```clarity
Errors returned:
├─ ERR_NOT_FOUND (u404) - Credential or delegation doesn't exist
├─ ERR_UNAUTHORIZED (u401) - Caller not authorized
├─ ERR_DELEGATION_EXPIRED (u411) - Delegation has expired
└─ ERR_INVALID_CREDENTIAL (u400) - Invalid verification type
```

## Testing Scenarios

### Scenario 1: Create and Use Delegation
```
1. Owner calls: delegate-credential(cred-id, delegated-principal, 1000)
2. Receives: delegation-id
3. Delegated calls: verify-with-delegation(delegation-id, proof-id, "age", 18)
4. Result: Verification succeeds
```

### Scenario 2: Revoke Delegation
```
1. Owner calls: revoke-delegation(delegation-id)
2. Delegated calls: verify-with-delegation(delegation-id, proof-id, "age", 18)
3. Result: ERR_DELEGATION_EXPIRED
```

### Scenario 3: Expired Delegation
```
1. Delegation created with period of 100 blocks
2. After 100 blocks pass
3. Delegated calls: verify-with-delegation(delegation-id, proof-id, "age", 18)
4. Result: ERR_DELEGATION_EXPIRED
```

