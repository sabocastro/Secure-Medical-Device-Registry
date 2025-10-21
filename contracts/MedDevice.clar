(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-NOT-AUTHORIZED (err u403))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-DEVICE-RECALLED (err u423))
(define-constant ERR-CERT-EXPIRED (err u410))
(define-constant ERR-CERT-REVOKED (err u411))

(define-data-var next-device-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var next-cert-id uint u1)
(define-data-var next-audit-id uint u1)
(define-data-var contract-owner principal tx-sender)

(define-map devices
  { device-id: uint }
  {
    serial-number: (string-ascii 64),
    manufacturer: (string-ascii 128),
    model: (string-ascii 128),
    device-type: (string-ascii 64),
    owner: principal,
    status: (string-ascii 32),
    manufacture-date: uint,
    registration-block: uint,
    is-recalled: bool,
    recall-reason: (optional (string-ascii 256))
  }
)

(define-map device-maintenance
  { maintenance-id: uint }
  {
    device-id: uint,
    maintenance-type: (string-ascii 64),
    description: (string-ascii 512),
    technician: principal,
    maintenance-date: uint,
    next-maintenance-due: (optional uint),
    cost: (optional uint)
  }
)

(define-map device-transfers
  { device-id: uint, transfer-block: uint }
  {
    from-owner: principal,
    to-owner: principal,
    transfer-reason: (string-ascii 256),
    approved: bool
  }
)

(define-map user-devices
  { owner: principal }
  { device-ids: (list 1000 uint) }
)

(define-map device-recalls
  { device-id: uint }
  {
    recall-date: uint,
    recall-authority: principal,
    severity-level: (string-ascii 16),
    affected-lot-numbers: (list 100 (string-ascii 32)),
    recall-notice: (string-ascii 1024)
  }
)

(define-map manufacturer-devices
  { manufacturer: (string-ascii 128) }
  { device-count: uint, device-ids: (list 10000 uint) }
)

(define-map authorized-certifiers
  { certifier: principal }
  { authorized: bool }
)

(define-map device-certifications
  { device-id: uint }
  { cert-ids: (list 50 uint) }
)

(define-map certifications
  { cert-id: uint }
  {
    device-id: uint,
    certifier: principal,
    cert-type: (string-ascii 64),
    issue-date: uint,
    expiration-date: uint,
    metadata: (string-ascii 256),
    is-revoked: bool,
    revoke-reason: (optional (string-ascii 256))
  }
)

(define-map certification-audit
  { audit-id: uint }
  {
    action: (string-ascii 16),
    cert-id: uint,
    caller: principal,
    timestamp: uint,
    reason: (optional (string-ascii 256))
  }
)

(define-public (register-device 
  (serial-number (string-ascii 64))
  (manufacturer (string-ascii 128))
  (model (string-ascii 128))
  (device-type (string-ascii 64))
  (manufacture-date uint))
  (let ((device-id (var-get next-device-id))
        (current-block stacks-block-height))
    (asserts! (> (len serial-number) u0) ERR-INVALID-INPUT)
    (asserts! (> (len manufacturer) u0) ERR-INVALID-INPUT)
    (asserts! (> (len model) u0) ERR-INVALID-INPUT)
    (asserts! (> (len device-type) u0) ERR-INVALID-INPUT)
    
    (map-set devices
      { device-id: device-id }
      {
        serial-number: serial-number,
        manufacturer: manufacturer,
        model: model,
        device-type: device-type,
        owner: tx-sender,
        status: "active",
        manufacture-date: manufacture-date,
        registration-block: current-block,
        is-recalled: false,
        recall-reason: none
      }
    )
    
    (update-user-devices tx-sender device-id)
    (update-manufacturer-devices manufacturer device-id)
    (var-set next-device-id (+ device-id u1))
    (ok device-id)
  )
)

(define-public (transfer-device (device-id uint) (new-owner principal) (reason (string-ascii 256)))
  (let ((device-data (unwrap! (map-get? devices { device-id: device-id }) ERR-NOT-FOUND))
        (current-block stacks-block-height))
    (asserts! (is-eq tx-sender (get owner device-data)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-recalled device-data)) ERR-DEVICE-RECALLED)
    (asserts! (not (is-eq tx-sender new-owner)) ERR-INVALID-INPUT)
    
    (map-set device-transfers
      { device-id: device-id, transfer-block: current-block }
      {
        from-owner: tx-sender,
        to-owner: new-owner,
        transfer-reason: reason,
        approved: false
      }
    )
    
    (ok true)
  )
)

(define-public (approve-transfer (device-id uint) (transfer-block uint))
  (let ((transfer-data (unwrap! (map-get? device-transfers { device-id: device-id, transfer-block: transfer-block }) ERR-NOT-FOUND))
        (device-data (unwrap! (map-get? devices { device-id: device-id }) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get to-owner transfer-data)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get approved transfer-data)) ERR-ALREADY-EXISTS)
    
    (map-set device-transfers
      { device-id: device-id, transfer-block: transfer-block }
      (merge transfer-data { approved: true })
    )
    
    (map-set devices
      { device-id: device-id }
      (merge device-data { owner: (get to-owner transfer-data) })
    )
    
    (remove-device-from-user (get from-owner transfer-data) device-id)
    (update-user-devices (get to-owner transfer-data) device-id)
    (ok true)
  )
)

(define-public (add-maintenance-record 
  (device-id uint)
  (maintenance-type (string-ascii 64))
  (description (string-ascii 512))
  (maintenance-date uint)
  (next-due (optional uint))
  (cost (optional uint)))
  (let ((device-data (unwrap! (map-get? devices { device-id: device-id }) ERR-NOT-FOUND))
        (maintenance-id (var-get next-maintenance-id)))
    (asserts! (is-eq tx-sender (get owner device-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len maintenance-type) u0) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)
    
    (map-set device-maintenance
      { maintenance-id: maintenance-id }
      {
        device-id: device-id,
        maintenance-type: maintenance-type,
        description: description,
        technician: tx-sender,
        maintenance-date: maintenance-date,
        next-maintenance-due: next-due,
        cost: cost
      }
    )
    
    (var-set next-maintenance-id (+ maintenance-id u1))
    (ok maintenance-id)
  )
)

(define-public (update-device-status (device-id uint) (new-status (string-ascii 32)))
  (let ((device-data (unwrap! (map-get? devices { device-id: device-id }) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get owner device-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len new-status) u0) ERR-INVALID-INPUT)
    
    (map-set devices
      { device-id: device-id }
      (merge device-data { status: new-status })
    )
    (ok true)
  )
)

(define-public (issue-recall 
  (device-id uint)
  (severity-level (string-ascii 16))
  (affected-lots (list 100 (string-ascii 32)))
  (recall-notice (string-ascii 1024)))
  (let ((device-data (unwrap! (map-get? devices { device-id: device-id }) ERR-NOT-FOUND))
        (current-block stacks-block-height))
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-recalled device-data)) ERR-ALREADY-EXISTS)
    
    (map-set devices
      { device-id: device-id }
      (merge device-data { 
        is-recalled: true, 
        recall-reason: (some (unwrap-panic (as-max-len? recall-notice u256))),
        status: "recalled"
      })
    )
    
    (map-set device-recalls
      { device-id: device-id }
      {
        recall-date: current-block,
        recall-authority: tx-sender,
        severity-level: severity-level,
        affected-lot-numbers: affected-lots,
        recall-notice: recall-notice
      }
    )
    
    (ok true)
  )
)

(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (authorize-certifier (certifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-set authorized-certifiers { certifier: certifier } { authorized: true })
    (ok true)
  )
)

(define-public (revoke-certifier (certifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-set authorized-certifiers { certifier: certifier } { authorized: false })
    (ok true)
  )
)

(define-public (issue-certification
  (device-id uint)
  (cert-type (string-ascii 64))
  (expiration-date uint)
  (metadata (string-ascii 256)))
  (let ((cert-id (var-get next-cert-id))
        (current-block stacks-block-height)
        (device-data (unwrap! (map-get? devices { device-id: device-id }) ERR-NOT-FOUND)))
    (asserts! (is-authorized-certifier tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> expiration-date current-block) ERR-INVALID-INPUT)
    (asserts! (> (len cert-type) u0) ERR-INVALID-INPUT)
    
    (map-set certifications
      { cert-id: cert-id }
      {
        device-id: device-id,
        certifier: tx-sender,
        cert-type: cert-type,
        issue-date: current-block,
        expiration-date: expiration-date,
        metadata: metadata,
        is-revoked: false,
        revoke-reason: none
      }
    )
    
    (add-cert-to-device device-id cert-id)
    (add-audit-record "issue" cert-id none)
    (var-set next-cert-id (+ cert-id u1))
    (ok cert-id)
  )
)

(define-public (renew-certification (cert-id uint) (new-expiration uint))
  (let ((cert-data (unwrap! (map-get? certifications { cert-id: cert-id }) ERR-NOT-FOUND))
        (current-block stacks-block-height))
    (asserts! (is-authorized-certifier tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> new-expiration current-block) ERR-INVALID-INPUT)
    (asserts! (not (get is-revoked cert-data)) ERR-CERT-REVOKED)
    
    (map-set certifications
      { cert-id: cert-id }
      (merge cert-data { expiration-date: new-expiration })
    )
    
    (add-audit-record "renew" cert-id none)
    (ok true)
  )
)

(define-public (revoke-certification (cert-id uint) (reason (string-ascii 256)))
  (let ((cert-data (unwrap! (map-get? certifications { cert-id: cert-id }) ERR-NOT-FOUND)))
    (asserts! (is-authorized-certifier tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-revoked cert-data)) ERR-ALREADY-EXISTS)
    
    (map-set certifications
      { cert-id: cert-id }
      (merge cert-data { is-revoked: true, revoke-reason: (some reason) })
    )
    
    (add-audit-record "revoke" cert-id (some reason))
    (ok true)
  )
)

(define-read-only (get-device (device-id uint))
  (map-get? devices { device-id: device-id })
)

(define-read-only (get-maintenance-record (maintenance-id uint))
  (map-get? device-maintenance { maintenance-id: maintenance-id })
)

(define-read-only (get-device-transfer (device-id uint) (transfer-block uint))
  (map-get? device-transfers { device-id: device-id, transfer-block: transfer-block })
)

(define-read-only (get-user-devices (owner principal))
  (default-to { device-ids: (list) } (map-get? user-devices { owner: owner }))
)

(define-read-only (get-recall-info (device-id uint))
  (map-get? device-recalls { device-id: device-id })
)

(define-read-only (get-manufacturer-devices (manufacturer (string-ascii 128)))
  (default-to { device-count: u0, device-ids: (list) } (map-get? manufacturer-devices { manufacturer: manufacturer }))
)

(define-read-only (is-device-recalled (device-id uint))
  (match (map-get? devices { device-id: device-id })
    device-data (get is-recalled device-data)
    false
  )
)

(define-read-only (get-next-device-id)
  (var-get next-device-id)
)

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

(define-read-only (get-device-certifications (device-id uint))
  (default-to { cert-ids: (list) } (map-get? device-certifications { device-id: device-id }))
)

(define-read-only (get-certification (cert-id uint))
  (map-get? certifications { cert-id: cert-id })
)

(define-read-only (is-device-compliant (device-id uint))
  (let ((device-certs (get cert-ids (get-device-certifications device-id)))
        (current-block stacks-block-height))
    (> (len (filter is-cert-valid device-certs)) u0)
  )
)

(define-read-only (is-authorized-certifier (certifier principal))
  (default-to false (get authorized (map-get? authorized-certifiers { certifier: certifier })))
)

(define-read-only (get-audit-record (audit-id uint))
  (map-get? certification-audit { audit-id: audit-id })
)

(define-private (update-user-devices (user principal) (device-id uint))
  (let ((current-devices (get device-ids (get-user-devices user))))
    (map-set user-devices
      { owner: user }
      { device-ids: (unwrap-panic (as-max-len? (append current-devices device-id) u1000)) }
    )
  )
)

(define-private (remove-device-from-user (user principal) (target-device-id uint))
  (let ((current-devices (get device-ids (get-user-devices user)))
        (filtered-devices (fold filter-device-helper current-devices { target: target-device-id, result: (list) })))
    (map-set user-devices
      { owner: user }
      { device-ids: (get result filtered-devices) }
    )
  )
)

(define-private (filter-device-helper (device-id uint) (acc { target: uint, result: (list 1000 uint) }))
  (if (is-eq device-id (get target acc))
    acc
    { target: (get target acc), result: (unwrap-panic (as-max-len? (append (get result acc) device-id) u1000)) }
  )
)

(define-private (update-manufacturer-devices (manufacturer (string-ascii 128)) (device-id uint))
  (let ((current-data (get-manufacturer-devices manufacturer)))
    (map-set manufacturer-devices
      { manufacturer: manufacturer }
      {
        device-count: (+ (get device-count current-data) u1),
        device-ids: (unwrap-panic (as-max-len? (append (get device-ids current-data) device-id) u10000))
      }
    )
  )
)

(define-private (add-cert-to-device (device-id uint) (cert-id uint))
  (let ((current-certs (get cert-ids (get-device-certifications device-id))))
    (map-set device-certifications
      { device-id: device-id }
      { cert-ids: (unwrap-panic (as-max-len? (append current-certs cert-id) u50)) }
    )
  )
)

(define-private (add-audit-record (action (string-ascii 16)) (cert-id uint) (reason (optional (string-ascii 256))))
  (let ((audit-id (var-get next-audit-id)))
    (map-set certification-audit
      { audit-id: audit-id }
      {
        action: action,
        cert-id: cert-id,
        caller: tx-sender,
        timestamp: stacks-block-height,
        reason: reason
      }
    )
    (var-set next-audit-id (+ audit-id u1))
  )
)

(define-private (is-cert-valid (cert-id uint))
  (match (map-get? certifications { cert-id: cert-id })
    cert-data
      (and
        (not (get is-revoked cert-data))
        (> (get expiration-date cert-data) stacks-block-height)
      )
    false
  )
)

(define-private (get-device-compliance-score (device-id uint))
  (let (
    (device-data (map-get? devices { device-id: device-id }))
    (cert-ids (get cert-ids (get-device-certifications device-id)))
  )
    (match device-data
      device (let (
        (is-recalled-flag (get is-recalled device))
        (valid-certs (filter is-cert-valid cert-ids))
        (has-valid-cert (> (len valid-certs) u0))
      )
        (if is-recalled-flag
          u0
          (if has-valid-cert u100 u50))
      )
      u0
    )
  )
)

(define-read-only (get-batch-device-summary (device-ids (list 50 uint)))
  (ok {
    total-queried: (len device-ids),
    device-count: (fold count-valid-devices device-ids { count: u0 }),
    summary-data: device-ids
  })
)

(define-private (count-valid-devices (device-id uint) (acc { count: uint }))
  (match (map-get? devices { device-id: device-id })
    device { count: (+ (get count acc) u1) }
    acc
  )
)

(define-read-only (get-device-status-batch (device-ids (list 50 uint)))
  (let (
    (statuses (map get-single-device-status device-ids))
  )
    (ok {
      total-devices: (len device-ids),
      device-statuses: statuses
    })
  )
)

(define-private (get-single-device-status (device-id uint))
  (match (map-get? devices { device-id: device-id })
    device {
      device-id: device-id,
      status: (get status device),
      is-recalled: (get is-recalled device),
      compliance-score: (get-device-compliance-score device-id)
    }
    {
      device-id: device-id,
      status: "not-found",
      is-recalled: false,
      compliance-score: u0
    }
  )
)

(define-read-only (get-high-compliance-devices (device-ids (list 50 uint)) (min-score uint))
  (ok (fold filter-high-compliance device-ids { compliant: (list), min: min-score }))
)

(define-private (filter-high-compliance (device-id uint) (acc { compliant: (list 50 uint), min: uint }))
  (let (
    (score (get-device-compliance-score device-id))
  )
    (if (>= score (get min acc))
      { compliant: (unwrap-panic (as-max-len? (append (get compliant acc) device-id) u50)), min: (get min acc) }
      acc
    )
  )
)

(define-read-only (batch-check-recalls (device-ids (list 50 uint)))
  (ok (map is-device-recalled device-ids))
)

