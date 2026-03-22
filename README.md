# LabLedger

Scientific Research Data Registry on Stacks — on-chain dataset ownership, collaboration agreements, and reproducibility proofs for multi-institution projects.

LabLedger provides a trustless, immutable ledger for registering research datasets, coordinating multi-institution collaborations, and attesting to the reproducibility of scientific findings. Every dataset, collaboration agreement, and reproducibility proof is anchored to the Stacks blockchain, giving researchers, institutions, and journals a tamper-evident audit trail.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Contract Architecture](#contract-architecture)
  - [Constants](#constants)
  - [Data Structures](#data-structures)
- [Contract Functions](#contract-functions)
  - [Institution Management](#institution-management)
  - [Dataset Management](#dataset-management)
  - [Collaboration Management](#collaboration-management)
  - [Reproducibility Proofs](#reproducibility-proofs)
  - [Read-Only Functions](#read-only-functions)
- [Error Reference](#error-reference)
- [Installation](#installation)
- [Running Tests](#running-tests)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)
- [Security Considerations](#security-considerations)
- [License](#license)

---

## Overview

Modern scientific research increasingly involves multiple institutions sharing data across organizational boundaries. Verifying dataset provenance, enforcing collaboration terms, and confirming that published results are reproducible are all pain points that rely on trust in centralized repositories.

LabLedger replaces that centralized trust with cryptographic proof. Institutions register on-chain. Dataset owners register a SHA-256 hash of their data and control who may access it. Collaboration agreements are anchored by a hash of the off-chain terms document, and every party signs on-chain. Reproducibility is proven by submitting a hash of the reproduced output, which can be verified, endorsed by peers, or disputed.

---

## Features

- **Institution registry** — Research organizations register a canonical identity (name + URI/DID) managed by a designated admin principal.
- **Dataset ownership and versioning** — Every dataset has a registered owner, a SHA-256 content hash, and a full immutable version history. Ownership can be transferred.
- **Granular access control** — Datasets are private by default. Owners grant explicit, optionally time-bounded read access to named principals.
- **Collaboration agreements** — Multi-institution projects are represented as on-chain collaborations with a hashed terms document, member roles, and a lifecycle status.
- **On-chain term signing** — Each collaboration member signs the terms document on-chain, creating an irrefutable record of acceptance.
- **Reproducibility proofs** — Any principal may submit a proof by hashing their reproduction method and output. Dataset owners or collaboration leads verify or reject it.
- **Peer endorsements** — Third parties may endorse a verified proof, building a network of attestations around high-confidence results.
- **Dispute mechanism** — Verified proofs can be disputed, flagging them for further review.
- **Audit-ready read-only queries** — Rich read-only functions expose summaries, version lookups, hash verification, and access checks.

---

## Contract Architecture

### Constants

**Visibility levels**

| Name | Value | Meaning |
|---|---|---|
| `VISIBILITY-PRIVATE` | `u0` | Only the owner and explicitly granted principals can read |
| `VISIBILITY-COLLAB` | `u1` | Restricted to collaboration members |
| `VISIBILITY-PUBLIC` | `u2` | No access restriction |

**Dataset status**

| Name | Value | Meaning |
|---|---|---|
| `STATUS-DRAFT` | `u0` | Not yet published |
| `STATUS-ACTIVE` | `u1` | Published and active |
| `STATUS-ARCHIVED` | `u2` | No longer actively maintained |
| `STATUS-RETRACTED` | `u3` | Retracted; updates are blocked |

**Collaboration status**

| Name | Value | Meaning |
|---|---|---|
| `COLLAB-PENDING` | `u0` | Awaiting member sign-on |
| `COLLAB-ACTIVE` | `u1` | Active project |
| `COLLAB-COMPLETED` | `u2` | Project concluded |
| `COLLAB-CANCELLED` | `u3` | Cancelled; no further changes |

**Reproducibility proof status**

| Name | Value | Meaning |
|---|---|---|
| `PROOF-PENDING` | `u0` | Submitted, awaiting resolution |
| `PROOF-VERIFIED` | `u1` | Accepted as valid |
| `PROOF-FAILED` | `u2` | Rejected |
| `PROOF-DISPUTED` | `u3` | Under dispute |

**Collaboration roles**

| Name | Value | Meaning |
|---|---|---|
| `ROLE-LEAD` | `u0` | Project lead; controls membership and status |
| `ROLE-CONTRIBUTOR` | `u1` | Active data contributor |
| `ROLE-OBSERVER` | `u2` | Read-only observer |
| `ROLE-VERIFIER` | `u3` | Designated to verify reproducibility proofs |

---

### Data Structures

**`institutions`** — Keyed by `institution-id`.

| Field | Type | Description |
|---|---|---|
| `name` | `string-ascii 128` | Display name of the institution |
| `uri` | `string-ascii 256` | Website URL or DID document URI |
| `admin` | `principal` | Controlling principal |
| `registered-at` | `uint` | Block height at registration |
| `is-active` | `bool` | Whether the institution is currently active |

**`datasets`** — Keyed by `dataset-id`.

| Field | Type | Description |
|---|---|---|
| `title` | `string-ascii 256` | Human-readable title |
| `description` | `string-ascii 512` | Abstract or description |
| `owner` | `principal` | Current owner |
| `institution-id` | `uint` | Owning institution; `u0` if none |
| `content-hash` | `buff 32` | SHA-256 of the raw dataset file |
| `metadata-uri` | `string-ascii 256` | URI pointing to extended metadata |
| `schema-version` | `string-ascii 32` | Schema version string |
| `keywords` | `string-ascii 256` | Comma-separated keyword list |
| `license` | `string-ascii 128` | SPDX identifier or license name |
| `visibility` | `uint` | One of the visibility constants |
| `status` | `uint` | One of the status constants |
| `created-at` | `uint` | Block height at creation |
| `updated-at` | `uint` | Block height of last modification |
| `version` | `uint` | Current version number |

**`dataset-versions`** — Keyed by `(dataset-id, version)`. Immutable history of content hash snapshots.

**`collaborations`** — Keyed by `collab-id`.

| Field | Type | Description |
|---|---|---|
| `title` | `string-ascii 256` | Project title |
| `description` | `string-ascii 512` | Project description |
| `lead-principal` | `principal` | Project lead |
| `terms-hash` | `buff 32` | SHA-256 of the off-chain terms document |
| `terms-uri` | `string-ascii 256` | URI to the terms document |
| `status` | `uint` | Collaboration lifecycle status |
| `start-block` | `uint` | Planned start block |
| `end-block` | `uint` | Planned end block; `u0` means open-ended |

**`collab-members`** — Keyed by `(collab-id, member principal)`. Tracks role, join date, and whether terms have been signed.

**`collab-datasets`** — Keyed by `(collab-id, dataset-id)`. Links datasets to a collaboration.

**`repro-proofs`** — Keyed by `proof-id`. Stores method and result hashes, submission metadata, and resolution state.

**`proof-endorsements`** — Keyed by `(proof-id, endorser principal)`. Peer attestations on verified proofs.

**`access-grants`** — Keyed by `(dataset-id, grantee principal)`. Explicit read grants with optional expiry.

---

## Contract Functions

### Institution Management

---

#### `register-institution`

```
(register-institution (name (string-ascii 128)) (uri (string-ascii 256)))
```

Registers a new institution on-chain. The calling principal becomes the institution admin. Each principal may control only one institution.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `name` | `string-ascii 128` | Institution display name (required, non-empty) |
| `uri` | `string-ascii 256` | Website URL or DID document URI |

**Returns** `(ok uint)` — the assigned `institution-id`.

**Errors** `ERR-INVALID-PARAM` if name is empty. `ERR-INSTITUTION-EXISTS` if `tx-sender` has already registered an institution.

---

#### `update-institution`

```
(update-institution (institution-id uint) (name (string-ascii 128)) (uri (string-ascii 256)))
```

Updates the name and URI of an existing institution. Only the institution admin may call this.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `institution-id` | `uint` | ID of the institution to update |
| `name` | `string-ascii 128` | New display name |
| `uri` | `string-ascii 256` | New URI |

**Returns** `(ok true)`.

**Errors** `ERR-INSTITUTION-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-PARAM`.

---

#### `deactivate-institution`

```
(deactivate-institution (institution-id uint))
```

Marks an institution as inactive. May be called by the institution admin or the contract owner.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `institution-id` | `uint` | ID of the institution to deactivate |

**Returns** `(ok true)`.

**Errors** `ERR-INSTITUTION-NOT-FOUND`, `ERR-NOT-AUTHORIZED`.

---

### Dataset Management

---

#### `register-dataset`

```
(register-dataset
  (title          (string-ascii 256))
  (description    (string-ascii 512))
  (content-hash   (buff 32))
  (metadata-uri   (string-ascii 256))
  (schema-version (string-ascii 32))
  (keywords       (string-ascii 256))
  (license        (string-ascii 128))
  (visibility     uint)
  (institution-id uint))
```

Registers a new dataset. The caller becomes the owner. An initial version snapshot (`version = 1`) is automatically recorded. The dataset starts in `STATUS-DRAFT`.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `title` | `string-ascii 256` | Dataset title (required, non-empty) |
| `description` | `string-ascii 512` | Abstract or description |
| `content-hash` | `buff 32` | SHA-256 hash of the raw dataset file |
| `metadata-uri` | `string-ascii 256` | URI to extended metadata (e.g., JSON-LD) |
| `schema-version` | `string-ascii 32` | Schema or data model version |
| `keywords` | `string-ascii 256` | Comma-separated keywords |
| `license` | `string-ascii 128` | License identifier |
| `visibility` | `uint` | `VISIBILITY-PRIVATE`, `VISIBILITY-COLLAB`, or `VISIBILITY-PUBLIC` |
| `institution-id` | `uint` | Owning institution ID; pass `u0` for none |

**Returns** `(ok uint)` — the assigned `dataset-id`.

**Errors** `ERR-INVALID-PARAM` if title is empty, content-hash is empty, or visibility is invalid.

---

#### `update-dataset-content`

```
(update-dataset-content
  (dataset-id   uint)
  (content-hash (buff 32))
  (metadata-uri (string-ascii 256))
  (change-note  (string-ascii 256)))
```

Updates the content hash of a dataset, bumping the version number and recording the old hash in the immutable version history. Only the dataset owner may call this. Retracted datasets cannot be updated.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Target dataset |
| `content-hash` | `buff 32` | SHA-256 of the new dataset content |
| `metadata-uri` | `string-ascii 256` | Updated metadata URI |
| `change-note` | `string-ascii 256` | Human-readable description of changes |

**Returns** `(ok uint)` — the new version number.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`, `ERR-INVALID-PARAM`.

---

#### `update-dataset-metadata`

```
(update-dataset-metadata
  (dataset-id     uint)
  (description    (string-ascii 512))
  (schema-version (string-ascii 32))
  (keywords       (string-ascii 256))
  (license        (string-ascii 128))
  (visibility     uint))
```

Updates non-content metadata fields without bumping the version. Only the dataset owner may call this. Retracted datasets cannot be updated.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Target dataset |
| `description` | `string-ascii 512` | Updated description |
| `schema-version` | `string-ascii 32` | Updated schema version |
| `keywords` | `string-ascii 256` | Updated keywords |
| `license` | `string-ascii 128` | Updated license |
| `visibility` | `uint` | Updated visibility setting |

**Returns** `(ok true)`.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`, `ERR-INVALID-PARAM`.

---

#### `set-dataset-status`

```
(set-dataset-status (dataset-id uint) (new-status uint))
```

Transitions a dataset to a new lifecycle status. Only the dataset owner may call this.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Target dataset |
| `new-status` | `uint` | One of `STATUS-DRAFT`, `STATUS-ACTIVE`, `STATUS-ARCHIVED`, `STATUS-RETRACTED` |

**Returns** `(ok true)`.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`.

---

#### `transfer-dataset-ownership`

```
(transfer-dataset-ownership (dataset-id uint) (new-owner principal))
```

Transfers ownership of a dataset to another principal. The caller must be the current owner. The new owner must differ from the caller.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Target dataset |
| `new-owner` | `principal` | Principal receiving ownership |

**Returns** `(ok true)`.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-PARAM`.

---

#### `grant-access`

```
(grant-access (dataset-id uint) (grantee principal) (expires-at uint))
```

Grants explicit read access to a named principal for a private or collaboration-visibility dataset. Pass `u0` for `expires-at` to grant permanent access.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Target dataset |
| `grantee` | `principal` | Principal receiving access |
| `expires-at` | `uint` | Block height at which the grant expires; `u0` for no expiry |

**Returns** `(ok true)`.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-PARAM`.

---

#### `revoke-access`

```
(revoke-access (dataset-id uint) (grantee principal))
```

Removes a previously granted read access entry. Only the dataset owner may call this.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Target dataset |
| `grantee` | `principal` | Principal whose access is being revoked |

**Returns** `(ok true)`.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`.

---

### Collaboration Management

---

#### `create-collaboration`

```
(create-collaboration
  (title       (string-ascii 256))
  (description (string-ascii 512))
  (terms-hash  (buff 32))
  (terms-uri   (string-ascii 256))
  (start-block uint)
  (end-block   uint))
```

Creates a new multi-institution collaboration project. The caller becomes the lead and is automatically added as a member with signed terms. The collaboration starts in `COLLAB-PENDING` status.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `title` | `string-ascii 256` | Project title |
| `description` | `string-ascii 512` | Project description |
| `terms-hash` | `buff 32` | SHA-256 of the off-chain collaboration terms document |
| `terms-uri` | `string-ascii 256` | URI to the terms document |
| `start-block` | `uint` | Planned start block height |
| `end-block` | `uint` | Planned end block height; `u0` for open-ended |

**Returns** `(ok uint)` — the assigned `collab-id`.

**Errors** `ERR-INVALID-PARAM` if title or terms-hash is empty, or if `end-block` is non-zero and not greater than `start-block`.

---

#### `add-collab-member`

```
(add-collab-member
  (collab-id      uint)
  (member         principal)
  (institution-id uint)
  (role           uint))
```

Adds a new member to a collaboration. Only the lead may call this. The member is added with `signed-terms = false` and must separately call `sign-collab-terms`.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `collab-id` | `uint` | Target collaboration |
| `member` | `principal` | Principal to add |
| `institution-id` | `uint` | Member's affiliated institution; `u0` for none |
| `role` | `uint` | One of `ROLE-LEAD`, `ROLE-CONTRIBUTOR`, `ROLE-OBSERVER`, `ROLE-VERIFIER` |

**Returns** `(ok true)`.

**Errors** `ERR-COLLAB-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`, `ERR-COLLAB-EXISTS`, `ERR-INVALID-PARAM`.

---

#### `sign-collab-terms`

```
(sign-collab-terms (collab-id uint))
```

Records the caller's on-chain acceptance of the collaboration terms. Each member must call this independently after being added. The lead's terms are auto-signed at creation.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `collab-id` | `uint` | Target collaboration |

**Returns** `(ok true)`.

**Errors** `ERR-COLLAB-NOT-FOUND`, `ERR-NOT-COLLABORATOR`, `ERR-INVALID-STATUS`, `ERR-ALREADY-SIGNED`.

---

#### `remove-collab-member`

```
(remove-collab-member (collab-id uint) (member principal))
```

Marks a member as inactive within a collaboration. The lead may remove any member; any member may remove themselves.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `collab-id` | `uint` | Target collaboration |
| `member` | `principal` | Member to remove |

**Returns** `(ok true)`.

**Errors** `ERR-COLLAB-NOT-FOUND`, `ERR-NOT-COLLABORATOR`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`.

---

#### `attach-dataset-to-collab`

```
(attach-dataset-to-collab
  (collab-id   uint)
  (dataset-id  uint)
  (access-note (string-ascii 256)))
```

Links a dataset to a collaboration. The caller must be both an active collaboration member and the owner of the dataset. Each dataset may be attached to a collaboration only once.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `collab-id` | `uint` | Target collaboration |
| `dataset-id` | `uint` | Dataset to attach |
| `access-note` | `string-ascii 256` | Free-text note about the access conditions within this collaboration |

**Returns** `(ok true)`.

**Errors** `ERR-COLLAB-NOT-FOUND`, `ERR-DATASET-NOT-FOUND`, `ERR-NOT-COLLABORATOR`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`, `ERR-DATASET-EXISTS`.

---

#### `set-collab-status`

```
(set-collab-status (collab-id uint) (new-status uint))
```

Transitions a collaboration to a new lifecycle status. Only the lead may call this.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `collab-id` | `uint` | Target collaboration |
| `new-status` | `uint` | One of `COLLAB-PENDING`, `COLLAB-ACTIVE`, `COLLAB-COMPLETED`, `COLLAB-CANCELLED` |

**Returns** `(ok true)`.

**Errors** `ERR-COLLAB-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`.

---

#### `update-collab-terms`

```
(update-collab-terms
  (collab-id  uint)
  (terms-hash (buff 32))
  (terms-uri  (string-ascii 256)))
```

Updates the terms document hash and URI for a collaboration. Only the lead may call this. Members who have already signed should be considered to have signed the previous version; re-signing workflows should be coordinated off-chain.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `collab-id` | `uint` | Target collaboration |
| `terms-hash` | `buff 32` | SHA-256 of the new terms document |
| `terms-uri` | `string-ascii 256` | URI to the new terms document |

**Returns** `(ok true)`.

**Errors** `ERR-COLLAB-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`, `ERR-INVALID-PARAM`.

---

### Reproducibility Proofs

---

#### `submit-repro-proof`

```
(submit-repro-proof
  (dataset-id     uint)
  (collab-id      uint)
  (method-hash    (buff 32))
  (result-hash    (buff 32))
  (method-uri     (string-ascii 256))
  (result-uri     (string-ascii 256))
  (notes          (string-ascii 512))
  (institution-id uint))
```

Submits a reproducibility proof for a dataset. The caller hashes their reproduction method document and their reproduced output, and registers both on-chain. Pass `u0` for `collab-id` for an independent proof. When a collab-id is provided, the caller must be an active member of that collaboration. The proof starts in `PROOF-PENDING` status.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `dataset-id` | `uint` | Dataset being reproduced |
| `collab-id` | `uint` | Associated collaboration; `u0` for independent |
| `method-hash` | `buff 32` | SHA-256 of the reproducibility method document |
| `result-hash` | `buff 32` | SHA-256 of the reproduced output |
| `method-uri` | `string-ascii 256` | URI to the method document |
| `result-uri` | `string-ascii 256` | URI to the reproduced output |
| `notes` | `string-ascii 512` | Free-text notes about the reproduction attempt |
| `institution-id` | `uint` | Submitter's institution; `u0` for none |

**Returns** `(ok uint)` — the assigned `proof-id`.

**Errors** `ERR-DATASET-NOT-FOUND`, `ERR-INVALID-STATUS`, `ERR-INVALID-PARAM`, `ERR-NOT-COLLABORATOR`.

---

#### `resolve-repro-proof`

```
(resolve-repro-proof (proof-id uint) (new-status uint))
```

Resolves a pending proof as verified or failed. Only the dataset owner or the collaboration lead (when a collab-id is attached) may call this.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `proof-id` | `uint` | Target proof |
| `new-status` | `uint` | Either `PROOF-VERIFIED` or `PROOF-FAILED` |

**Returns** `(ok true)`.

**Errors** `ERR-PROOF-NOT-FOUND`, `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`.

---

#### `dispute-repro-proof`

```
(dispute-repro-proof (proof-id uint))
```

Flags a resolved proof as disputed. The dataset owner or any active member of the associated collaboration may raise a dispute. Pending and already-disputed proofs cannot be disputed again.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `proof-id` | `uint` | Target proof |

**Returns** `(ok true)`.

**Errors** `ERR-PROOF-NOT-FOUND`, `ERR-DATASET-NOT-FOUND`, `ERR-NOT-AUTHORIZED`, `ERR-INVALID-STATUS`.

---

#### `endorse-repro-proof`

```
(endorse-repro-proof
  (proof-id       uint)
  (institution-id uint)
  (comment        (string-ascii 256)))
```

Adds a peer endorsement to an already-verified proof. The original submitter may not endorse their own proof. Each principal may endorse a given proof only once.

**Parameters**

| Name | Type | Description |
|---|---|---|
| `proof-id` | `uint` | Target proof (must be `PROOF-VERIFIED`) |
| `institution-id` | `uint` | Endorsing institution; `u0` for none |
| `comment` | `string-ascii 256` | Free-text endorsement comment |

**Returns** `(ok true)`.

**Errors** `ERR-PROOF-NOT-FOUND`, `ERR-INVALID-STATUS`, `ERR-ALREADY-SIGNED`, `ERR-INVALID-PARAM`.

---

### Read-Only Functions

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-institution` | `institution-id uint` | `(optional {...})` | Full institution record |
| `get-institution-by-admin` | `admin principal` | `(optional {...})` | Institution ID lookup by admin principal |
| `get-dataset` | `dataset-id uint` | `(optional {...})` | Full dataset record |
| `get-dataset-version` | `dataset-id uint, version uint` | `(optional {...})` | Historical version snapshot |
| `get-access-grant` | `dataset-id uint, grantee principal` | `(optional {...})` | Access grant record |
| `get-collaboration` | `collab-id uint` | `(optional {...})` | Full collaboration record |
| `get-collab-member` | `collab-id uint, member principal` | `(optional {...})` | Collaboration member record |
| `get-collab-dataset` | `collab-id uint, dataset-id uint` | `(optional {...})` | Dataset-collaboration link record |
| `get-repro-proof` | `proof-id uint` | `(optional {...})` | Full reproducibility proof record |
| `get-proof-endorsement` | `proof-id uint, endorser principal` | `(optional {...})` | Endorsement record |
| `get-dataset-nonce` | — | `uint` | Total number of datasets registered |
| `get-institution-nonce` | — | `uint` | Total number of institutions registered |
| `get-collab-nonce` | — | `uint` | Total number of collaborations created |
| `get-proof-nonce` | — | `uint` | Total number of proofs submitted |
| `check-dataset-access` | `dataset-id uint, caller principal` | `(ok bool)` | Whether a principal can read a dataset |
| `verify-dataset-hash` | `dataset-id uint, hash (buff 32)` | `(ok bool)` | Whether a hash matches the current dataset content hash |
| `verify-version-hash` | `dataset-id uint, version uint, hash (buff 32)` | `(ok bool)` | Whether a hash matches a specific historical version |
| `get-dataset-summary` | `dataset-id uint` | `(ok {...})` | Compact summary of key dataset fields |
| `get-proof-summary` | `proof-id uint` | `(ok {...})` | Compact summary of key proof fields |

---

## Error Reference

| Constant | Code | Thrown When |
|---|---|---|
| `ERR-NOT-AUTHORIZED` | `u100` | Caller does not have permission for the operation |
| `ERR-DATASET-NOT-FOUND` | `u101` | Dataset ID does not exist |
| `ERR-DATASET-EXISTS` | `u102` | Dataset already attached to this collaboration |
| `ERR-COLLAB-NOT-FOUND` | `u103` | Collaboration ID does not exist |
| `ERR-COLLAB-EXISTS` | `u104` | Member already exists in the collaboration |
| `ERR-PROOF-NOT-FOUND` | `u105` | Proof ID does not exist |
| `ERR-PROOF-EXISTS` | `u106` | Reserved for duplicate proof detection |
| `ERR-INVALID-STATUS` | `u107` | Operation not permitted in the current status |
| `ERR-INVALID-PARAM` | `u108` | A parameter failed a validation check |
| `ERR-NOT-COLLABORATOR` | `u109` | Caller is not an active collaboration member |
| `ERR-INSTITUTION-NOT-FOUND` | `u110` | Institution ID does not exist |
| `ERR-INSTITUTION-EXISTS` | `u111` | Caller already has a registered institution |
| `ERR-ALREADY-SIGNED` | `u112` | Terms already signed or proof already endorsed by this principal |
| `ERR-TERMS-NOT-ACTIVE` | `u113` | Reserved for future terms lifecycle enforcement |
| `ERR-ACCESS-DENIED` | `u114` | Reserved for future granular access checks |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org/) v18 or later (for test runner)
- [Git](https://git-scm.com/)

### Install Clarinet

On macOS with Homebrew:

```
brew install clarinet
```

On Linux or Windows (via Cargo):

```
cargo install clarinet
```

Verify the installation:

```
clarinet --version
```

### Clone and Initialize

```
git clone https://github.com/your-org/labledger.git
cd labledger
clarinet check
```

`clarinet check` parses the Clarity source and reports any syntax or type errors.

---

## Running Tests

Run the full unit test suite using Clarinet's built-in test runner:

```
clarinet test
```

To run a specific test file:

```
clarinet test tests/labledger_test.ts
```

To open the interactive Clarinet console and call contract functions manually:

```
clarinet console
```

Inside the console, you can call any public function. Example:

```
(contract-call? .labledger register-institution "MIT Media Lab" "https://media.mit.edu")
```

---

## Deployment

### Devnet (Local)

Start a local devnet environment:

```
clarinet devnet start
```

This launches a local Stacks blockchain, a Bitcoin node, and an API server. The contract is automatically deployed to the devnet using the configuration in `Clarinet.toml`.

### Testnet

1. Ensure you have a funded testnet wallet. You can get STX from the [Stacks testnet faucet](https://explorer.hiro.so/sandbox/faucet?chain=testnet).

2. Add your deployer account to `Clarinet.toml` under `[accounts]`.

3. Deploy using the Stacks CLI:

```
stx deploy_contract labledger.clar labledger 2000 0 <private-key> --testnet
```

Or use Clarinet with deployment plans:

```
clarinet deployments apply --devnet
clarinet deployments apply --testnet
```

4. Verify deployment by looking up the contract on the [Hiro Explorer (testnet)](https://explorer.hiro.so/?chain=testnet).

### Mainnet

1. Ensure your deployer address holds sufficient STX to cover the deployment transaction fee and contract storage cost.

2. Audit the contract thoroughly before mainnet deployment. Consider a third-party audit for production use.

3. Deploy using the Stacks CLI with the `--mainnet` flag, or via a deployment plan:

```
clarinet deployments apply --mainnet
```

4. Verify on the [Hiro Explorer (mainnet)](https://explorer.hiro.so/).

---

## Usage Examples

The following examples show typical on-chain interactions using the Clarinet console.

### Register an institution and a dataset

```
;; Register your institution
(contract-call? .labledger register-institution
  "Stanford Research Institute"
  "https://www.sri.com")

;; Register a dataset (replace hash with actual SHA-256 bytes)
(contract-call? .labledger register-dataset
  "Protein Folding Dataset v1"
  "Experimental data from 2025 folding trials."
  0x4a5b6c7d8e9f0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b
  "https://data.sri.com/protein-v1/metadata.json"
  "1.0.0"
  "proteomics,folding,2025"
  "CC-BY-4.0"
  u1    ;; VISIBILITY-COLLAB
  u1)   ;; institution-id from register-institution
```

### Create a collaboration and add members

```
;; Create the collaboration
(contract-call? .labledger create-collaboration
  "Cross-Institution Folding Study"
  "Joint study between SRI, MIT, and Caltech."
  0xdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeefdeadbeef
  "https://collab.sri.com/terms/folding-study-v1.pdf"
  u100000   ;; start-block
  u200000)  ;; end-block

;; Add a collaborating researcher
(contract-call? .labledger add-collab-member
  u1          ;; collab-id
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; member principal
  u2          ;; institution-id (MIT)
  u1)         ;; ROLE-CONTRIBUTOR
```

### Submit and verify a reproducibility proof

```
;; Researcher at MIT submits a proof
(contract-call? .labledger submit-repro-proof
  u1    ;; dataset-id
  u1    ;; collab-id
  0xaabbccddeeff00112233445566778899aabbccddeeff00112233445566778899
  0x99887766554433221100ffeeddccbbaa99887766554433221100ffeeddccbbaa
  "https://mit.edu/proofs/folding/method.pdf"
  "https://mit.edu/proofs/folding/results.zip"
  "Full reproduction using the same hardware configuration."
  u2)   ;; MIT institution-id

;; Dataset owner resolves it as verified
(contract-call? .labledger resolve-repro-proof u1 u1)  ;; PROOF-VERIFIED

;; A third institution endorses the proof
(contract-call? .labledger endorse-repro-proof
  u1    ;; proof-id
  u3    ;; Caltech institution-id
  "Independent review confirms methodology is sound.")
```

### Verify a dataset hash off-chain

```
;; Returns (ok true) if the hash matches the current content hash
(contract-call? .labledger verify-dataset-hash
  u1
  0x4a5b6c7d8e9f0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b)

;; Verify against a specific historical version
(contract-call? .labledger verify-version-hash u1 u1
  0x4a5b6c7d8e9f0a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6e7f8a9b0c1d2e3f4a5b)
```

---

## Security Considerations

- **Hash integrity** — LabLedger stores SHA-256 hashes, not the data itself. The actual datasets must be stored off-chain (e.g., IPFS, institutional servers). The on-chain hash is only as trustworthy as the process used to compute and submit it. Callers should independently verify the hash of any dataset they retrieve from the off-chain URI before treating it as authentic.

- **Access grant expiry** — The contract stores an `expires-at` block height for access grants, but it does not enforce expiry at the protocol level during reads. Off-chain tooling and front-ends are responsible for checking `expires-at` against the current block height before displaying data.

- **Terms re-signing** — When `update-collab-terms` is called, existing members' `signed-terms` flags are not reset. Collaboration leads should manage the off-chain communication needed to collect fresh signatures if the terms change materially.

- **Contract owner privilege** — The `CONTRACT-OWNER` constant is set at deploy time to `tx-sender`. The contract owner can deactivate any institution. This privilege should be held by a multisig principal in production deployments.

- **No on-chain enumeration** — The contract does not provide list or enumeration functions. Indexing all datasets, collaborations, or proofs requires reading events from the chain or using the nonce getters combined with sequential ID lookups through an off-chain indexer.

- **Role assignment** — Roles are stored but not granularly enforced beyond `ROLE-LEAD` checks in the current contract version. Consumers should treat roles as informational metadata for off-chain coordination unless the contract is extended with role-based guards.

---

## License

This project is released under the MIT License. See `LICENSE` for details.