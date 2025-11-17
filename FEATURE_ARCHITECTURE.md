# Credential Delegation System - Architecture

## System Flow Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    CREDENTIAL DELEGATION SYSTEM                 │
└─────────────────────────────────────────────────────────────────┘

STEP 1: DELEGATION CREATION
─────────────────────────────
Credential Owner
       │
       ├─ Calls: delegate-credential(credential-id, delegated-to, period)
       │
       ├─ Validates: Credential exists
       │
       ├─ Generates: Unique delegation-id
       │
       ├─ Stores: Delegation record with:
       │   - credential-owner (tx-sender)
       │   - delegated-to (target principal)
       │   - credential-id (reference)
       │   - expires-at (block height)
       │   - is-revoked (false)
       │   - created-at (current block)
       │
       └─ Returns: delegation-id


STEP 2: DELEGATED VERIFICATION
───────────────────────────────
Delegated Principal
       │
       ├─ Calls: verify-with-delegation(delegation-id, proof-id, type, threshold)
       │
       ├─ Validates:
       │   ├─ Delegation exists
       │   ├─ Delegation not revoked
       │   ├─ Delegation not expired
       │   └─ Caller is delegated-to principal
       │
       ├─ Executes: Appropriate verification
       │   ├─ If type="age": verify-age-proof(proof-id, threshold)
       │   └─ If type="eligibility": verify-eligibility-proof(proof-id, threshold)
       │
       └─ Returns: Verification result


STEP 3: DELEGATION REVOCATION
──────────────────────────────
Credential Owner
       │
       ├─ Calls: revoke-delegation(delegation-id)
       │
       ├─ Validates:
       │   ├─ Delegation exists
       │   └─ Caller is credential-owner
       │
       ├─ Updates: is-revoked = true
       │
       └─ Returns: (ok true)


DATA STRUCTURES
───────────────

credential-delegations map:
{
  delegation-id: (buff 32)
  ├─ credential-owner: principal
  ├─ delegated-to: principal
  ├─ credential-id: (buff 32)
  ├─ expires-at: uint
  ├─ is-revoked: bool
  └─ created-at: uint
}

next-delegation-nonce: uint
  └─ Incremented for each delegation


VALIDATION LOGIC
────────────────

is-delegation-valid(delegation-id):
  ├─ Check: delegation exists
  ├─ Check: is-revoked == false
  ├─ Check: stacks-block-height < expires-at
  └─ Return: true/false


AUTHORIZATION CHECKS
─────────────────────

delegate-credential:
  └─ Credential must exist

revoke-delegation:
  └─ Caller must be credential-owner

verify-with-delegation:
  ├─ Delegation must be valid
  └─ Caller must be delegated-to principal


ERROR HANDLING
──────────────

ERR_NOT_FOUND (u404)
  └─ Credential or delegation doesn't exist

ERR_UNAUTHORIZED (u401)
  └─ Caller not authorized for operation

ERR_DELEGATION_EXPIRED (u411)
  └─ Delegation has expired

ERR_INVALID_CREDENTIAL (u400)
  └─ Invalid verification type


INTEGRATION POINTS
──────────────────

verify-with-delegation integrates with:
  ├─ verify-age-proof(proof-id, threshold)
  └─ verify-eligibility-proof(proof-id, threshold)

Both existing verification functions work unchanged.


SECURITY PROPERTIES
────────────────────

✓ Time-bound: Delegations expire automatically
✓ Revocable: Can be revoked immediately
✓ Auditable: All records on-chain
✓ Authorized: Only owner can revoke
✓ Verified: Only delegated principal can use
✓ Isolated: Doesn't affect existing functions

