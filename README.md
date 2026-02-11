# 🔐 ZK Credential Verification System

A privacy-preserving credential verification system built on Stacks blockchain that enables users to prove age and eligibility without revealing their full identity.

## ✨ Features

- 🏛️ **Trusted Issuer Registration** - Government agencies and institutions can register as credential issuers
- 🆔 **Privacy-First Credentials** - Issue credentials with hashed personal data for maximum privacy
- 🔢 **Age Verification** - Prove minimum age requirements without revealing exact birth date
- ✅ **Eligibility Proofs** - Demonstrate qualification levels without exposing sensitive details
- 🔄 **Verification Requests** - Create and fulfill verification requests with cryptographic proofs
- ⚡ **Revocation Support** - Issuers can revoke compromised or invalid credentials

## 🚀 Quick Start

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

1. Clone this repository:
```bash
git clone https://github.com/your-username/zk-credential-verification.git
cd zk-credential-verification
```

2. Check project status:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

## 📋 Usage Guide

### 1. 🏛️ Register as Credential Issuer

First, trusted institutions must register as credential issuers:

```clarity
(contract-call? .zk-credential-verification register-issuer "Government ID Authority")
```

### 2. 🆔 Issue Credential

Once registered, issuers can create credentials for users:

```clarity
(contract-call? .zk-credential-verification issue-credential
  0x1234...  ;; subject-hash (hashed personal data)
  0x5678...  ;; age-proof-hash (hashed age proof)
  u5         ;; eligibility-level (1-10 scale)
  u52560     ;; validity-period (in blocks, ~1 year)
)
```

### 3. 🔢 Create Age Proof

Users can generate age proofs without revealing their exact birth date:

```clarity
(contract-call? .zk-credential-verification create-age-proof
  0xabcd...  ;; credential-id
  u21        ;; min-age to prove
  0x9876...  ;; proof-hash (cryptographic proof)
)
```

### 4. ✅ Create Eligibility Proof

Prove eligibility level for specific services:

```clarity
(contract-call? .zk-credential-verification create-eligibility-proof
  0xabcd...  ;; credential-id
  u3         ;; required-level
  0xefgh...  ;; proof-hash
)
```

### 5. 🔍 Verify Proofs

Anyone can verify submitted proofs:

```clarity
;; Verify age proof
(contract-call? .zk-credential-verification verify-age-proof
  0x1111...  ;; proof-id
  u18        ;; minimum age requirement
)

;; Verify eligibility proof
(contract-call? .zk-credential-verification verify-eligibility-proof
  0x2222...  ;; proof-id
  u2         ;; minimum eligibility level
)
```

### 6. 📝 Request and Fulfill Verification

Create verification requests and fulfill them with proofs:

```clarity
;; Create verification request
(contract-call? .zk-credential-verification request-verification
  0xabcd...    ;; credential-id
  "age"        ;; verification-type
  u21          ;; threshold (min age)
)

;; Fulfill verification request
(contract-call? .zk-credential-verification fulfill-verification-request
  0x3333...    ;; request-id
  0x4444...    ;; proof-id
)
```

## 🔍 Read-Only Functions

Query contract state without transactions:

```clarity
;; Check if principal is valid issuer
(contract-call? .zk-credential-verification is-valid-issuer 'SP1234...)

;; Check credential expiration
(contract-call? .zk-credential-verification is-credential-expired 0xabcd...)

;; Get credential details
(contract-call? .zk-credential-verification get-credential 0xabcd...)

;; Get verification request status
(contract-call? .zk-credential-verification get-verification-request 0x5555...)
```

## 🏗️ Architecture

### Core Components

1. **Credential Issuers** - Trusted entities that can issue credentials
2. **Credentials** - Privacy-preserving identity documents with hashed data
3. **Age Proofs** - Cryptographic proofs of minimum age without revealing exact age
4. **Eligibility Proofs** - Proofs of qualification levels for services
5. **Verification Requests** - Formal requests for credential verification

### Data Privacy

- 🔒 Personal data is stored as hashes, never in plaintext
- 🎭 Users can prove properties (age ≥ 21) without revealing exact values
- 🔐 Cryptographic proofs ensure integrity without exposing sensitive information
- ⚡ Selective disclosure allows sharing only necessary information

## 🛠️ Development

### Testing

```bash
# Run all tests
clarinet test

# Check contract syntax
clarinet check

# Start local development environment
clarinet integrate
```

### Contract Structure

- `credential-issuers` - Map of registered credential authorities
- `credentials` - Map of issued credentials with hashed data
- `age-proofs` - Map of age verification proofs
- `eligibility-proofs` - Map of eligibility verification proofs
- `verification-requests` - Map of pending/completed verification requests

## 🚨 Security Considerations

- Only registered issuers can create credentials
- Credentials can be revoked by their issuers
- All proofs are cryptographically verified
- Expired credentials are automatically rejected
- Hash-based storage prevents data exposure

## 📄 License

MIT License - see LICENSE file for details

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📧 Support

For questions and support, please open an issue on GitHub.

---

Built with ❤️ for privacy and security on Stacks blockchain.
