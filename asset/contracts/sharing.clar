;; Digital Asset Revenue Sharing System
;; A robust contract for managing digital asset transactions and automatic revenue distribution

;; Constants
(define-constant admin-address tx-sender)
(define-constant error-admin-only (err u100))
(define-constant error-not-found (err u101))
(define-constant error-unauthorized (err u102))
(define-constant error-invalid-percentage (err u103))
(define-constant error-already-exists (err u104))
(define-constant error-insufficient-funds (err u105))
(define-constant error-invalid-recipient (err u106))
(define-constant error-transfer-failed (err u107))

;; Data Variables
(define-data-var service-fee-percentage uint u250) ;; 2.5% (basis points)

;; Data Maps
(define-map asset-metadata
    { asset-id: uint }
    {
        originator: principal,
        commission-percentage: uint,
        total-transactions: uint,
        total-commissions: uint
    }
)

(define-map asset-holders
    { asset-id: uint }
    { holder: principal }
)

(define-map commission-beneficiaries
    { asset-id: uint, beneficiary: principal }
    { allocation-percentage: uint }
)

(define-map user-commission-balance
    { account: principal }
    { amount: uint }
)

(define-map transaction-history
    { asset-id: uint, transaction-id: uint }
    {
        vendor: principal,
        purchaser: principal,
        cost: uint,
        commission-paid: uint,
        timestamp: uint
    }
)

(define-data-var next-transaction-id uint u0)

;; Read-only functions
(define-read-only (get-asset-metadata (asset-id uint))
    (map-get? asset-metadata { asset-id: asset-id })
)

(define-read-only (get-asset-holder (asset-id uint))
    (map-get? asset-holders { asset-id: asset-id })
)

(define-read-only (get-commission-beneficiary (asset-id uint) (beneficiary principal))
    (map-get? commission-beneficiaries { asset-id: asset-id, beneficiary: beneficiary })
)

(define-read-only (get-account-balance (account principal))
    (default-to { amount: u0 } (map-get? user-commission-balance { account: account }))
)

(define-read-only (get-service-fee)
    (var-get service-fee-percentage)
)

(define-read-only (calculate-commission (cost uint) (commission-percentage uint))
    (/ (* cost commission-percentage) u10000)
)

(define-read-only (get-transaction-history (asset-id uint) (transaction-id uint))
    (map-get? transaction-history { asset-id: asset-id, transaction-id: transaction-id })
)

;; Private functions
(define-private (add-to-account (account principal) (value uint))
    (let ((current-amount (get amount (get-account-balance account))))
        (begin
            (map-set user-commission-balance
                { account: account }
                { amount: (+ current-amount value) }
            )
            true
        )
    )
)

;; Public functions
(define-public (mint-asset (asset-id uint) (commission-percentage uint))
    (begin
        (asserts! (<= commission-percentage u1000) error-invalid-percentage) ;; Max 10%
        (asserts! (is-none (map-get? asset-metadata { asset-id: asset-id })) error-already-exists)
        
        (map-set asset-metadata
            { asset-id: asset-id }
            {
                originator: tx-sender,
                commission-percentage: commission-percentage,
                total-transactions: u0,
                total-commissions: u0
            }
        )
        (map-set asset-holders
            { asset-id: asset-id }
            { holder: tx-sender }
        )
        (ok true)
    )
)

(define-public (transfer-asset (asset-id uint) (recipient principal))
    (let ((holder-data (unwrap! (get-asset-holder asset-id) error-not-found)))
        (asserts! (is-eq tx-sender (get holder holder-data)) error-unauthorized)
        (asserts! (not (is-eq recipient tx-sender)) error-invalid-recipient)
        
        (map-set asset-holders
            { asset-id: asset-id }
            { holder: recipient }
        )
        (ok true)
    )
)

(define-public (sell-asset (asset-id uint) (purchaser principal) (cost uint))
    (let (
        (holder-data (unwrap! (get-asset-holder asset-id) error-not-found))
        (metadata (unwrap! (get-asset-metadata asset-id) error-not-found))
        (commission-amount (calculate-commission cost (get commission-percentage metadata)))
        (service-fee (calculate-commission cost (var-get service-fee-percentage)))
        (vendor-amount (- (- cost commission-amount) service-fee))
        (transaction-id (var-get next-transaction-id))
    )
        (asserts! (is-eq tx-sender (get holder holder-data)) error-unauthorized)
        (asserts! (>= cost (+ commission-amount service-fee)) error-insufficient-funds)
        
        (try! (stx-transfer? cost purchaser tx-sender))
        (try! (stx-transfer? vendor-amount tx-sender tx-sender))
        (try! (stx-transfer? service-fee tx-sender admin-address))
        
        (add-to-account (get originator metadata) commission-amount)
        
        (map-set asset-holders { asset-id: asset-id } { holder: purchaser })
        (map-set asset-metadata
            { asset-id: asset-id }
            (merge metadata {
                total-transactions: (+ (get total-transactions metadata) u1),
                total-commissions: (+ (get total-commissions metadata) commission-amount)
            })
        )
        
        (map-set transaction-history
            { asset-id: asset-id, transaction-id: transaction-id }
            {
                vendor: tx-sender,
                purchaser: purchaser,
                cost: cost,
                commission-paid: commission-amount,
                timestamp: block-height
            }
        )
        
        (var-set next-transaction-id (+ transaction-id u1))
        (ok true)
    )
)

(define-public (withdraw-commissions)
    (let (
        (balance-data (get-account-balance tx-sender))
        (value (get amount balance-data))
    )
        (asserts! (> value u0) error-insufficient-funds)
        
        (map-set user-commission-balance
            { account: tx-sender }
            { amount: u0 }
        )
        
        (match (stx-transfer? value admin-address tx-sender)
            success (ok value)
            error error-transfer-failed
        )
    )
)

(define-public (add-commission-beneficiary (asset-id uint) (beneficiary principal) (allocation uint))
    (let ((metadata (unwrap! (get-asset-metadata asset-id) error-not-found)))
        (asserts! (is-eq tx-sender (get originator metadata)) error-unauthorized)
        (asserts! (<= allocation u10000) error-invalid-percentage)
        
        (map-set commission-beneficiaries
            { asset-id: asset-id, beneficiary: beneficiary }
            { allocation-percentage: allocation }
        )
        (ok true)
    )
)

(define-public (update-service-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender admin-address) error-admin-only)
        (asserts! (<= new-fee u1000) error-invalid-percentage)
        (var-set service-fee-percentage new-fee)
        (ok true)
    )
)

(define-public (update-commission-percentage (asset-id uint) (new-percentage uint))
    (let ((metadata (unwrap! (get-asset-metadata asset-id) error-not-found)))
        (asserts! (is-eq tx-sender (get originator metadata)) error-unauthorized)
        (asserts! (<= new-percentage u1000) error-invalid-percentage)
        
        (map-set asset-metadata
            { asset-id: asset-id }
            (merge metadata { commission-percentage: new-percentage })
        )
        (ok true)
    )
)

(define-public (burn-asset (asset-id uint))
    (let ((holder-data (unwrap! (get-asset-holder asset-id) error-not-found)))
        (asserts! (is-eq tx-sender (get holder holder-data)) error-unauthorized)
        (map-delete asset-holders { asset-id: asset-id })
        (map-delete asset-metadata { asset-id: asset-id })
        (ok true)
    )
)