;; LabLedger - Scientific Research Data Registry
;; Dataset ownership, collaboration terms, and reproducibility proofs
;; for multi-institution projects.

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-DATASET-NOT-FOUND     (err u101))
(define-constant ERR-DATASET-EXISTS        (err u102))
(define-constant ERR-COLLAB-NOT-FOUND      (err u103))
(define-constant ERR-COLLAB-EXISTS         (err u104))
(define-constant ERR-PROOF-NOT-FOUND       (err u105))
(define-constant ERR-PROOF-EXISTS          (err u106))
(define-constant ERR-INVALID-STATUS        (err u107))
(define-constant ERR-INVALID-PARAM         (err u108))
(define-constant ERR-NOT-COLLABORATOR      (err u109))
(define-constant ERR-INSTITUTION-NOT-FOUND (err u110))
(define-constant ERR-INSTITUTION-EXISTS    (err u111))
(define-constant ERR-ALREADY-SIGNED        (err u112))
(define-constant ERR-TERMS-NOT-ACTIVE      (err u113))
(define-constant ERR-ACCESS-DENIED         (err u114))

;; Dataset visibility
(define-constant VISIBILITY-PRIVATE  u0)
(define-constant VISIBILITY-COLLAB   u1)
(define-constant VISIBILITY-PUBLIC   u2)

;; Dataset status
(define-constant STATUS-DRAFT      u0)
(define-constant STATUS-ACTIVE     u1)
(define-constant STATUS-ARCHIVED   u2)
(define-constant STATUS-RETRACTED  u3)

;; Collaboration status
(define-constant COLLAB-PENDING    u0)
(define-constant COLLAB-ACTIVE     u1)
(define-constant COLLAB-COMPLETED  u2)
(define-constant COLLAB-CANCELLED  u3)

;; Reproducibility proof status
(define-constant PROOF-PENDING     u0)
(define-constant PROOF-VERIFIED    u1)
(define-constant PROOF-FAILED      u2)
(define-constant PROOF-DISPUTED    u3)

;; Roles within a collaboration
(define-constant ROLE-LEAD         u0)
(define-constant ROLE-CONTRIBUTOR  u1)
(define-constant ROLE-OBSERVER     u2)
(define-constant ROLE-VERIFIER     u3)

;; ============================================================
;; DATA VARS
;; ============================================================

(define-data-var dataset-nonce       uint u0)
(define-data-var institution-nonce   uint u0)
(define-data-var collab-nonce        uint u0)
(define-data-var proof-nonce         uint u0)

;; ============================================================
;; DATA MAPS
;; ============================================================

;; Institutions: registered research organizations
(define-map institutions
  { institution-id: uint }
  {
    name:          (string-ascii 128),
    uri:           (string-ascii 256),  ;; website / DID
    admin:         principal,
    registered-at: uint,
    is-active:     bool
  }
)

;; Index: principal -> institution-id
(define-map principal-to-institution
  { admin: principal }
  { institution-id: uint }
)

;; Datasets: core research data records
(define-map datasets
  { dataset-id: uint }
  {
    title:          (string-ascii 256),
    description:    (string-ascii 512),
    owner:          principal,
    institution-id: uint,             ;; owning institution (0 = none)
    content-hash:   (buff 32),        ;; SHA-256 of the raw dataset
    metadata-uri:   (string-ascii 256),
    schema-version: (string-ascii 32),
    keywords:       (string-ascii 256),
    license:        (string-ascii 128),
    visibility:     uint,
    status:         uint,
    created-at:     uint,
    updated-at:     uint,
    version:        uint
  }
)

;; Dataset versions: immutable history of content-hash changes
(define-map dataset-versions
  { dataset-id: uint, version: uint }
  {
    content-hash: (buff 32),
    metadata-uri: (string-ascii 256),
    recorded-by:  principal,
    recorded-at:  uint,
    change-note:  (string-ascii 256)
  }
)

;; Collaborations: multi-institution project agreements
(define-map collaborations
  { collab-id: uint }
  {
    title:          (string-ascii 256),
    description:    (string-ascii 512),
    lead-principal: principal,
    terms-hash:     (buff 32),          ;; SHA-256 of off-chain terms document
    terms-uri:      (string-ascii 256),
    status:         uint,
    created-at:     uint,
    updated-at:     uint,
    start-block:    uint,
    end-block:      uint                ;; 0 = open-ended
  }
)

;; Collaboration members
(define-map collab-members
  { collab-id: uint, member: principal }
  {
    institution-id: uint,
    role:           uint,
    joined-at:      uint,
    signed-terms:   bool,
    signed-at:      uint,
    is-active:      bool
  }
)

;; Datasets attached to a collaboration
(define-map collab-datasets
  { collab-id: uint, dataset-id: uint }
  {
    added-by:    principal,
    added-at:    uint,
    access-note: (string-ascii 256)
  }
)

;; Reproducibility proofs: attestations that a dataset can be reproduced
(define-map repro-proofs
  { proof-id: uint }
  {
    dataset-id:     uint,
    collab-id:      uint,             ;; 0 = independent proof
    submitted-by:   principal,
    institution-id: uint,
    method-hash:    (buff 32),        ;; SHA-256 of reproducibility method doc
    result-hash:    (buff 32),        ;; SHA-256 of reproduced output
    method-uri:     (string-ascii 256),
    result-uri:     (string-ascii 256),
    notes:          (string-ascii 512),
    status:         uint,
    submitted-at:   uint,
    resolved-at:    uint,
    resolved-by:    (optional principal)
  }
)

;; Proof endorsements: secondary attestors vouching for a proof
(define-map proof-endorsements
  { proof-id: uint, endorser: principal }
  {
    institution-id: uint,
    endorsed-at:    uint,
    comment:        (string-ascii 256)
  }
)

;; Access grants: explicit read access to private/collab datasets
(define-map access-grants
  { dataset-id: uint, grantee: principal }
  {
    granted-by: principal,
    granted-at: uint,
    expires-at: uint    ;; 0 = no expiry
  }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (dataset-exists (dataset-id uint))
  (is-some (map-get? datasets { dataset-id: dataset-id }))
)

(define-private (collab-exists (collab-id uint))
  (is-some (map-get? collaborations { collab-id: collab-id }))
)

(define-private (is-dataset-owner (dataset-id uint) (caller principal))
  (match (map-get? datasets { dataset-id: dataset-id })
    dataset (is-eq (get owner dataset) caller)
    false
  )
)

(define-private (is-collab-lead (collab-id uint) (caller principal))
  (match (map-get? collaborations { collab-id: collab-id })
    collab (is-eq (get lead-principal collab) caller)
    false
  )
)

(define-private (is-active-collab-member (collab-id uint) (caller principal))
  (match (map-get? collab-members { collab-id: collab-id, member: caller })
    member (get is-active member)
    false
  )
)

(define-private (has-signed-terms (collab-id uint) (caller principal))
  (match (map-get? collab-members { collab-id: collab-id, member: caller })
    member (get signed-terms member)
    false
  )
)

(define-private (can-read-dataset (dataset-id uint) (caller principal))
  (match (map-get? datasets { dataset-id: dataset-id })
    ds
      (let ((vis   (get visibility ds))
            (owner (get owner ds)))
        (if (is-eq vis VISIBILITY-PUBLIC)
          true
          (if (is-eq caller owner)
            true
            (if (is-some (map-get? access-grants { dataset-id: dataset-id, grantee: caller }))
              true
              false
            )
          )
        )
      )
    false
  )
)

;; ============================================================
;; INSTITUTION MANAGEMENT
;; ============================================================

;; Register a new institution
(define-public (register-institution
    (name (string-ascii 128))
    (uri  (string-ascii 256)))
  (let ((new-id (+ (var-get institution-nonce) u1)))
    (asserts! (> (len name) u0) ERR-INVALID-PARAM)
    (asserts! (is-none (map-get? principal-to-institution { admin: tx-sender }))
              ERR-INSTITUTION-EXISTS)
    (map-set institutions
      { institution-id: new-id }
      {
        name:          name,
        uri:           uri,
        admin:         tx-sender,
        registered-at: stacks-block-height,
        is-active:     true
      }
    )
    (map-set principal-to-institution
      { admin: tx-sender }
      { institution-id: new-id }
    )
    (var-set institution-nonce new-id)
    (ok new-id)
  )
)

;; Update institution metadata (admin only)
(define-public (update-institution
    (institution-id uint)
    (name           (string-ascii 128))
    (uri            (string-ascii 256)))
  (let ((inst (unwrap! (map-get? institutions { institution-id: institution-id })
                       ERR-INSTITUTION-NOT-FOUND)))
    (asserts! (is-eq (get admin inst) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0)                  ERR-INVALID-PARAM)
    (map-set institutions
      { institution-id: institution-id }
      (merge inst { name: name, uri: uri })
    )
    (ok true)
  )
)

;; Deactivate an institution (contract owner or institution admin)
(define-public (deactivate-institution (institution-id uint))
  (let ((inst (unwrap! (map-get? institutions { institution-id: institution-id })
                       ERR-INSTITUTION-NOT-FOUND)))
    (asserts! (or (is-eq (get admin inst) tx-sender) (is-contract-owner))
              ERR-NOT-AUTHORIZED)
    (map-set institutions
      { institution-id: institution-id }
      (merge inst { is-active: false })
    )
    (ok true)
  )
)

;; ============================================================
;; DATASET MANAGEMENT
;; ============================================================

;; Register a new dataset
(define-public (register-dataset
    (title          (string-ascii 256))
    (description    (string-ascii 512))
    (content-hash   (buff 32))
    (metadata-uri   (string-ascii 256))
    (schema-version (string-ascii 32))
    (keywords       (string-ascii 256))
    (license        (string-ascii 128))
    (visibility     uint)
    (institution-id uint))
  (let ((new-id  (+ (var-get dataset-nonce) u1))
        (version u1))
    (asserts! (> (len title) u0)        ERR-INVALID-PARAM)
    (asserts! (> (len content-hash) u0) ERR-INVALID-PARAM)
    (asserts! (or (is-eq visibility VISIBILITY-PRIVATE)
                  (is-eq visibility VISIBILITY-COLLAB)
                  (is-eq visibility VISIBILITY-PUBLIC))
              ERR-INVALID-PARAM)
    (map-set datasets
      { dataset-id: new-id }
      {
        title:          title,
        description:    description,
        owner:          tx-sender,
        institution-id: institution-id,
        content-hash:   content-hash,
        metadata-uri:   metadata-uri,
        schema-version: schema-version,
        keywords:       keywords,
        license:        license,
        visibility:     visibility,
        status:         STATUS-DRAFT,
        created-at:     stacks-block-height,
        updated-at:     stacks-block-height,
        version:        version
      }
    )
    ;; Record the first version snapshot
    (map-set dataset-versions
      { dataset-id: new-id, version: version }
      {
        content-hash: content-hash,
        metadata-uri: metadata-uri,
        recorded-by:  tx-sender,
        recorded-at:  stacks-block-height,
        change-note:  "initial registration"
      }
    )
    (var-set dataset-nonce new-id)
    (ok new-id)
  )
)

;; Update dataset content (owner only) - bumps version and records history
(define-public (update-dataset-content
    (dataset-id   uint)
    (content-hash (buff 32))
    (metadata-uri (string-ascii 256))
    (change-note  (string-ascii 256)))
  (let ((ds          (unwrap! (map-get? datasets { dataset-id: dataset-id })
                              ERR-DATASET-NOT-FOUND))
        (new-version (+ (get version ds) u1)))
    (asserts! (is-eq (get owner ds) tx-sender)              ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status ds) STATUS-RETRACTED)) ERR-INVALID-STATUS)
    (asserts! (> (len content-hash) u0)                     ERR-INVALID-PARAM)
    (map-set datasets
      { dataset-id: dataset-id }
      (merge ds {
        content-hash: content-hash,
        metadata-uri: metadata-uri,
        updated-at:   stacks-block-height,
        version:      new-version
      })
    )
    (map-set dataset-versions
      { dataset-id: dataset-id, version: new-version }
      {
        content-hash: content-hash,
        metadata-uri: metadata-uri,
        recorded-by:  tx-sender,
        recorded-at:  stacks-block-height,
        change-note:  change-note
      }
    )
    (ok new-version)
  )
)

;; Update dataset metadata non-content fields (owner only)
(define-public (update-dataset-metadata
    (dataset-id     uint)
    (description    (string-ascii 512))
    (schema-version (string-ascii 32))
    (keywords       (string-ascii 256))
    (license        (string-ascii 128))
    (visibility     uint))
  (let ((ds (unwrap! (map-get? datasets { dataset-id: dataset-id })
                     ERR-DATASET-NOT-FOUND)))
    (asserts! (is-eq (get owner ds) tx-sender)              ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status ds) STATUS-RETRACTED)) ERR-INVALID-STATUS)
    (asserts! (or (is-eq visibility VISIBILITY-PRIVATE)
                  (is-eq visibility VISIBILITY-COLLAB)
                  (is-eq visibility VISIBILITY-PUBLIC))
              ERR-INVALID-PARAM)
    (map-set datasets
      { dataset-id: dataset-id }
      (merge ds {
        description:    description,
        schema-version: schema-version,
        keywords:       keywords,
        license:        license,
        visibility:     visibility,
        updated-at:     stacks-block-height
      })
    )
    (ok true)
  )
)

;; Set dataset lifecycle status (owner only)
(define-public (set-dataset-status (dataset-id uint) (new-status uint))
  (let ((ds (unwrap! (map-get? datasets { dataset-id: dataset-id })
                     ERR-DATASET-NOT-FOUND)))
    (asserts! (is-eq (get owner ds) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq new-status STATUS-DRAFT)
                  (is-eq new-status STATUS-ACTIVE)
                  (is-eq new-status STATUS-ARCHIVED)
                  (is-eq new-status STATUS-RETRACTED))
              ERR-INVALID-STATUS)
    (map-set datasets
      { dataset-id: dataset-id }
      (merge ds { status: new-status, updated-at: stacks-block-height })
    )
    (ok true)
  )
)

;; Transfer dataset ownership to another principal
(define-public (transfer-dataset-ownership (dataset-id uint) (new-owner principal))
  (let ((ds (unwrap! (map-get? datasets { dataset-id: dataset-id })
                     ERR-DATASET-NOT-FOUND)))
    (asserts! (is-eq (get owner ds) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq new-owner tx-sender)) ERR-INVALID-PARAM)
    (map-set datasets
      { dataset-id: dataset-id }
      (merge ds { owner: new-owner, updated-at: stacks-block-height })
    )
    (ok true)
  )
)

;; Grant explicit read access to a private/collab dataset
(define-public (grant-access
    (dataset-id uint)
    (grantee    principal)
    (expires-at uint))
  (let ((ds (unwrap! (map-get? datasets { dataset-id: dataset-id })
                     ERR-DATASET-NOT-FOUND)))
    (asserts! (is-eq (get owner ds) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq grantee tx-sender))  ERR-INVALID-PARAM)
    (map-set access-grants
      { dataset-id: dataset-id, grantee: grantee }
      {
        granted-by: tx-sender,
        granted-at: stacks-block-height,
        expires-at: expires-at
      }
    )
    (ok true)
  )
)

;; Revoke a previously granted read access
(define-public (revoke-access (dataset-id uint) (grantee principal))
  (let ((ds (unwrap! (map-get? datasets { dataset-id: dataset-id })
                     ERR-DATASET-NOT-FOUND)))
    (asserts! (is-eq (get owner ds) tx-sender) ERR-NOT-AUTHORIZED)
    (map-delete access-grants { dataset-id: dataset-id, grantee: grantee })
    (ok true)
  )
)

;; ============================================================
;; COLLABORATION MANAGEMENT
;; ============================================================

;; Create a new collaboration project
(define-public (create-collaboration
    (title       (string-ascii 256))
    (description (string-ascii 512))
    (terms-hash  (buff 32))
    (terms-uri   (string-ascii 256))
    (start-block uint)
    (end-block   uint))
  (let ((new-id (+ (var-get collab-nonce) u1)))
    (asserts! (> (len title) u0)      ERR-INVALID-PARAM)
    (asserts! (> (len terms-hash) u0) ERR-INVALID-PARAM)
    (asserts! (or (is-eq end-block u0)
                  (> end-block start-block))
              ERR-INVALID-PARAM)
    (map-set collaborations
      { collab-id: new-id }
      {
        title:          title,
        description:    description,
        lead-principal: tx-sender,
        terms-hash:     terms-hash,
        terms-uri:      terms-uri,
        status:         COLLAB-PENDING,
        created-at:     stacks-block-height,
        updated-at:     stacks-block-height,
        start-block:    start-block,
        end-block:      end-block
      }
    )
    ;; Auto-add the creator as lead member with signed terms
    (map-set collab-members
      { collab-id: new-id, member: tx-sender }
      {
        institution-id: u0,
        role:           ROLE-LEAD,
        joined-at:      stacks-block-height,
        signed-terms:   true,
        signed-at:      stacks-block-height,
        is-active:      true
      }
    )
    (var-set collab-nonce new-id)
    (ok new-id)
  )
)

;; Add a member to a collaboration (lead only)
(define-public (add-collab-member
    (collab-id      uint)
    (member         principal)
    (institution-id uint)
    (role           uint))
  (let ((collab (unwrap! (map-get? collaborations { collab-id: collab-id })
                         ERR-COLLAB-NOT-FOUND)))
    (asserts! (is-eq (get lead-principal collab) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status collab) COLLAB-CANCELLED)) ERR-INVALID-STATUS)
    (asserts! (is-none (map-get? collab-members { collab-id: collab-id, member: member }))
              ERR-COLLAB-EXISTS)
    (asserts! (or (is-eq role ROLE-LEAD)
                  (is-eq role ROLE-CONTRIBUTOR)
                  (is-eq role ROLE-OBSERVER)
                  (is-eq role ROLE-VERIFIER))
              ERR-INVALID-PARAM)
    (map-set collab-members
      { collab-id: collab-id, member: member }
      {
        institution-id: institution-id,
        role:           role,
        joined-at:      stacks-block-height,
        signed-terms:   false,
        signed-at:      u0,
        is-active:      true
      }
    )
    (ok true)
  )
)

;; Sign the collaboration terms document (member accepting the agreement)
(define-public (sign-collab-terms (collab-id uint))
  (let ((collab     (unwrap! (map-get? collaborations { collab-id: collab-id })
                             ERR-COLLAB-NOT-FOUND))
        (membership (unwrap! (map-get? collab-members { collab-id: collab-id, member: tx-sender })
                             ERR-NOT-COLLABORATOR)))
    (asserts! (not (is-eq (get status collab) COLLAB-CANCELLED)) ERR-INVALID-STATUS)
    (asserts! (not (get signed-terms membership))                ERR-ALREADY-SIGNED)
    (map-set collab-members
      { collab-id: collab-id, member: tx-sender }
      (merge membership { signed-terms: true, signed-at: stacks-block-height })
    )
    (ok true)
  )
)

;; Remove a member from a collaboration (lead only, or self-removal)
(define-public (remove-collab-member (collab-id uint) (member principal))
  (let ((collab     (unwrap! (map-get? collaborations { collab-id: collab-id })
                             ERR-COLLAB-NOT-FOUND))
        (membership (unwrap! (map-get? collab-members { collab-id: collab-id, member: member })
                             ERR-NOT-COLLABORATOR)))
    (asserts! (or (is-eq (get lead-principal collab) tx-sender)
                  (is-eq member tx-sender))
              ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status collab) COLLAB-CANCELLED)) ERR-INVALID-STATUS)
    (map-set collab-members
      { collab-id: collab-id, member: member }
      (merge membership { is-active: false })
    )
    (ok true)
  )
)

;; Attach a dataset to a collaboration (member must own the dataset)
(define-public (attach-dataset-to-collab
    (collab-id   uint)
    (dataset-id  uint)
    (access-note (string-ascii 256)))
  (let ((collab (unwrap! (map-get? collaborations { collab-id: collab-id })
                         ERR-COLLAB-NOT-FOUND))
        (ds     (unwrap! (map-get? datasets { dataset-id: dataset-id })
                         ERR-DATASET-NOT-FOUND)))
    (asserts! (is-active-collab-member collab-id tx-sender) ERR-NOT-COLLABORATOR)
    (asserts! (is-eq (get owner ds) tx-sender)              ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status collab) COLLAB-CANCELLED)) ERR-INVALID-STATUS)
    (asserts! (is-none (map-get? collab-datasets { collab-id: collab-id, dataset-id: dataset-id }))
              ERR-DATASET-EXISTS)
    (map-set collab-datasets
      { collab-id: collab-id, dataset-id: dataset-id }
      {
        added-by:    tx-sender,
        added-at:    stacks-block-height,
        access-note: access-note
      }
    )
    (ok true)
  )
)

;; Update collaboration lifecycle status (lead only)
(define-public (set-collab-status (collab-id uint) (new-status uint))
  (let ((collab (unwrap! (map-get? collaborations { collab-id: collab-id })
                         ERR-COLLAB-NOT-FOUND)))
    (asserts! (is-eq (get lead-principal collab) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq new-status COLLAB-PENDING)
                  (is-eq new-status COLLAB-ACTIVE)
                  (is-eq new-status COLLAB-COMPLETED)
                  (is-eq new-status COLLAB-CANCELLED))
              ERR-INVALID-STATUS)
    (map-set collaborations
      { collab-id: collab-id }
      (merge collab { status: new-status, updated-at: stacks-block-height })
    )
    (ok true)
  )
)

;; Update collaboration terms (lead only)
(define-public (update-collab-terms
    (collab-id  uint)
    (terms-hash (buff 32))
    (terms-uri  (string-ascii 256)))
  (let ((collab (unwrap! (map-get? collaborations { collab-id: collab-id })
                         ERR-COLLAB-NOT-FOUND)))
    (asserts! (is-eq (get lead-principal collab) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status collab) COLLAB-CANCELLED)) ERR-INVALID-STATUS)
    (asserts! (> (len terms-hash) u0) ERR-INVALID-PARAM)
    (map-set collaborations
      { collab-id: collab-id }
      (merge collab {
        terms-hash: terms-hash,
        terms-uri:  terms-uri,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; ============================================================
;; REPRODUCIBILITY PROOFS
;; ============================================================

;; Submit a reproducibility proof for a dataset
(define-public (submit-repro-proof
    (dataset-id     uint)
    (collab-id      uint)
    (method-hash    (buff 32))
    (result-hash    (buff 32))
    (method-uri     (string-ascii 256))
    (result-uri     (string-ascii 256))
    (notes          (string-ascii 512))
    (institution-id uint))
  (let ((new-id (+ (var-get proof-nonce) u1))
        (ds     (unwrap! (map-get? datasets { dataset-id: dataset-id })
                         ERR-DATASET-NOT-FOUND)))
    (asserts! (not (is-eq (get status ds) STATUS-RETRACTED)) ERR-INVALID-STATUS)
    (asserts! (> (len method-hash) u0) ERR-INVALID-PARAM)
    (asserts! (> (len result-hash) u0) ERR-INVALID-PARAM)
    ;; If a collab-id is provided, caller must be an active member
    (asserts! (or (is-eq collab-id u0)
                  (is-active-collab-member collab-id tx-sender))
              ERR-NOT-COLLABORATOR)
    (map-set repro-proofs
      { proof-id: new-id }
      {
        dataset-id:     dataset-id,
        collab-id:      collab-id,
        submitted-by:   tx-sender,
        institution-id: institution-id,
        method-hash:    method-hash,
        result-hash:    result-hash,
        method-uri:     method-uri,
        result-uri:     result-uri,
        notes:          notes,
        status:         PROOF-PENDING,
        submitted-at:   stacks-block-height,
        resolved-at:    u0,
        resolved-by:    none
      }
    )
    (var-set proof-nonce new-id)
    (ok new-id)
  )
)

;; Resolve a proof as verified or failed (dataset owner or collab lead)
(define-public (resolve-repro-proof (proof-id uint) (new-status uint))
  (let ((proof (unwrap! (map-get? repro-proofs { proof-id: proof-id })
                        ERR-PROOF-NOT-FOUND))
        (ds    (unwrap! (map-get? datasets { dataset-id: (get dataset-id proof) })
                        ERR-DATASET-NOT-FOUND)))
    (asserts! (or (is-eq (get owner ds) tx-sender)
                  (and (not (is-eq (get collab-id proof) u0))
                       (is-collab-lead (get collab-id proof) tx-sender)))
              ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status proof) PROOF-PENDING) ERR-INVALID-STATUS)
    (asserts! (or (is-eq new-status PROOF-VERIFIED)
                  (is-eq new-status PROOF-FAILED))
              ERR-INVALID-STATUS)
    (map-set repro-proofs
      { proof-id: proof-id }
      (merge proof {
        status:      new-status,
        resolved-at: stacks-block-height,
        resolved-by: (some tx-sender)
      })
    )
    (ok true)
  )
)

;; Dispute a resolved proof (dataset owner or active collaboration member)
(define-public (dispute-repro-proof (proof-id uint))
  (let ((proof (unwrap! (map-get? repro-proofs { proof-id: proof-id })
                        ERR-PROOF-NOT-FOUND))
        (ds    (unwrap! (map-get? datasets { dataset-id: (get dataset-id proof) })
                        ERR-DATASET-NOT-FOUND)))
    (asserts! (or (is-eq (get owner ds) tx-sender)
                  (and (not (is-eq (get collab-id proof) u0))
                       (is-active-collab-member (get collab-id proof) tx-sender)))
              ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status proof) PROOF-PENDING))  ERR-INVALID-STATUS)
    (asserts! (not (is-eq (get status proof) PROOF-DISPUTED)) ERR-INVALID-STATUS)
    (map-set repro-proofs
      { proof-id: proof-id }
      (merge proof { status: PROOF-DISPUTED })
    )
    (ok true)
  )
)

;; Endorse an already-verified proof (peer attestation)
(define-public (endorse-repro-proof
    (proof-id       uint)
    (institution-id uint)
    (comment        (string-ascii 256)))
  (let ((proof (unwrap! (map-get? repro-proofs { proof-id: proof-id })
                        ERR-PROOF-NOT-FOUND)))
    (asserts! (is-eq (get status proof) PROOF-VERIFIED) ERR-INVALID-STATUS)
    (asserts! (is-none (map-get? proof-endorsements { proof-id: proof-id, endorser: tx-sender }))
              ERR-ALREADY-SIGNED)
    (asserts! (not (is-eq (get submitted-by proof) tx-sender)) ERR-INVALID-PARAM)
    (map-set proof-endorsements
      { proof-id: proof-id, endorser: tx-sender }
      {
        institution-id: institution-id,
        endorsed-at:    stacks-block-height,
        comment:        comment
      }
    )
    (ok true)
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

(define-read-only (get-institution (institution-id uint))
  (map-get? institutions { institution-id: institution-id })
)

(define-read-only (get-institution-by-admin (admin principal))
  (map-get? principal-to-institution { admin: admin })
)

(define-read-only (get-dataset (dataset-id uint))
  (map-get? datasets { dataset-id: dataset-id })
)

(define-read-only (get-dataset-version (dataset-id uint) (version uint))
  (map-get? dataset-versions { dataset-id: dataset-id, version: version })
)

(define-read-only (get-access-grant (dataset-id uint) (grantee principal))
  (map-get? access-grants { dataset-id: dataset-id, grantee: grantee })
)

(define-read-only (get-collaboration (collab-id uint))
  (map-get? collaborations { collab-id: collab-id })
)

(define-read-only (get-collab-member (collab-id uint) (member principal))
  (map-get? collab-members { collab-id: collab-id, member: member })
)

(define-read-only (get-collab-dataset (collab-id uint) (dataset-id uint))
  (map-get? collab-datasets { collab-id: collab-id, dataset-id: dataset-id })
)

(define-read-only (get-repro-proof (proof-id uint))
  (map-get? repro-proofs { proof-id: proof-id })
)

(define-read-only (get-proof-endorsement (proof-id uint) (endorser principal))
  (map-get? proof-endorsements { proof-id: proof-id, endorser: endorser })
)

(define-read-only (get-dataset-nonce)
  (var-get dataset-nonce)
)

(define-read-only (get-institution-nonce)
  (var-get institution-nonce)
)

(define-read-only (get-collab-nonce)
  (var-get collab-nonce)
)

(define-read-only (get-proof-nonce)
  (var-get proof-nonce)
)

;; Check whether a caller can read a dataset
(define-read-only (check-dataset-access (dataset-id uint) (caller principal))
  (ok (can-read-dataset dataset-id caller))
)

;; Verify that a content-hash matches the latest recorded hash for a dataset
(define-read-only (verify-dataset-hash (dataset-id uint) (hash (buff 32)))
  (match (map-get? datasets { dataset-id: dataset-id })
    ds (ok (is-eq (get content-hash ds) hash))
    ERR-DATASET-NOT-FOUND
  )
)

;; Verify a content-hash against a specific historical version
(define-read-only (verify-version-hash (dataset-id uint) (version uint) (hash (buff 32)))
  (match (map-get? dataset-versions { dataset-id: dataset-id, version: version })
    v (ok (is-eq (get content-hash v) hash))
    ERR-DATASET-NOT-FOUND
  )
)

;; Quick summary of a dataset for status checks
(define-read-only (get-dataset-summary (dataset-id uint))
  (match (map-get? datasets { dataset-id: dataset-id })
    ds (ok {
          dataset-id:   dataset-id,
          title:        (get title ds),
          owner:        (get owner ds),
          status:       (get status ds),
          visibility:   (get visibility ds),
          version:      (get version ds),
          content-hash: (get content-hash ds),
          created-at:   (get created-at ds),
          updated-at:   (get updated-at ds)
        })
    ERR-DATASET-NOT-FOUND
  )
)

;; Quick summary of a reproducibility proof
(define-read-only (get-proof-summary (proof-id uint))
  (match (map-get? repro-proofs { proof-id: proof-id })
    p (ok {
          proof-id:     proof-id,
          dataset-id:   (get dataset-id p),
          collab-id:    (get collab-id p),
          submitted-by: (get submitted-by p),
          status:       (get status p),
          submitted-at: (get submitted-at p),
          resolved-at:  (get resolved-at p),
          resolved-by:  (get resolved-by p)
        })
    ERR-PROOF-NOT-FOUND
  )
)
