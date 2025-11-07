;; AI Model Marketplace - Decentralized Platform for Machine Learning Model Trading Contract
;; 
;; This smart contract implements a comprehensive marketplace where AI/ML practitioners can:
;; - Register and monetize their trained machine learning models
;; - Purchase time-based licenses to access models
;; - Transfer licenses between users
;; - Track model performance metrics and revenue
;; - Manage model lifecycle and pricing
;;
;; The platform handles automated payments, license expiration, and commission distribution
;; while maintaining full transparency through on-chain verification.

;; Error code definitions for transaction failures and validation
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-DUPLICATE-ENTRY (err u102))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u103))
(define-constant ERR-LICENSE-EXPIRED (err u104))
(define-constant ERR-ACCESS-DENIED (err u105))
(define-constant ERR-INVALID-PARAMETERS (err u106))
(define-constant ERR-SERVICE-UNAVAILABLE (err u107))
(define-constant ERR-PAYMENT-TRANSFER-FAILED (err u108))

;; Contract administrator for governance operations
(define-constant contract-administrator tx-sender)

;; Platform economic parameters for fee calculation
(define-constant platform-fee-rate u250) ;; 2.5% commission on all transactions
(define-constant percentage-basis-points u10000) ;; Used for percentage calculations (100.00%)
(define-constant maximum-platform-fee u1000) ;; 10% maximum commission cap

;; License duration constraints in blocks (approximately 10 minutes per block)
(define-constant minimum-license-blocks u144) ;; Roughly 1 day minimum
(define-constant maximum-license-blocks u52560) ;; Roughly 1 year maximum

;; Model pricing and size constraints
(define-constant minimum-model-price u1000) ;; Minimum price in microSTX
(define-constant maximum-model-filesize u1000000000) ;; 1GB maximum model size
(define-constant maximum-accuracy-score u10000) ;; 100% represented in basis points

;; License transfer fee for secondary market transactions
(define-constant license-transfer-cost u50000) ;; 0.05 STX transfer fee

;; Marketplace state variables that can be modified by governance
(define-data-var next-available-model-id uint u1)
(define-data-var current-commission-percentage uint platform-fee-rate)
(define-data-var is-marketplace-operational bool true)
(define-data-var cumulative-trading-volume uint u0)
(define-data-var total-registered-models uint u0)

;; Core data map storing AI model metadata and ownership information
(define-map registered-ai-models
  { model-identifier: uint }
  {
    model-owner: principal,
    model-title: (string-ascii 64),
    model-description: (string-ascii 256),
    license-price: uint,
    license-duration-blocks: uint,
    is-available: bool,
    registration-block: uint,
    total-purchases: uint
  }
)

;; Tracks active and expired user licenses for model access
(define-map user-model-licenses
  { model-identifier: uint, license-holder: principal }
  {
    expiration-block: uint,
    purchase-block: uint,
    payment-amount: uint,
    is-active: bool
  }
)

;; Stores technical specifications and performance metrics for models
(define-map model-technical-data
  { model-identifier: uint }
  {
    version-string: (string-ascii 16),
    content-hash: (string-ascii 64),
    file-size-bytes: uint,
    performance-accuracy: uint
  }
)

;; Financial tracking for model revenue and platform fees
(define-map model-financial-metrics
  { model-identifier: uint }
  {
    accumulated-revenue: uint,
    current-active-licenses: uint,
    collected-platform-fees: uint
  }
)

;; Retrieves complete model registration information by ID
(define-read-only (get-model-by-id (model-identifier uint))
  (map-get? registered-ai-models { model-identifier: model-identifier })
)

;; Checks if a specific user has a license for a given model
(define-read-only (get-user-license-info (model-identifier uint) (license-holder principal))
  (map-get? user-model-licenses { model-identifier: model-identifier, license-holder: license-holder })
)

;; Retrieves technical specifications for a registered model
(define-read-only (get-model-technical-specs (model-identifier uint))
  (map-get? model-technical-data { model-identifier: model-identifier })
)

;; Gets financial performance data for a specific model
(define-read-only (get-model-financial-data (model-identifier uint))
  (map-get? model-financial-metrics { model-identifier: model-identifier })
)

;; Validates whether a user's license is currently active and not expired
(define-read-only (is-license-currently-valid (model-identifier uint) (license-holder principal))
  (match (get-user-license-info model-identifier license-holder)
    license-record (and 
      (>= (get expiration-block license-record) block-height) 
      (get is-active license-record))
    false
  )
)

;; Calculates platform commission based on transaction amount
(define-read-only (calculate-platform-commission (transaction-amount uint))
  (/ (* transaction-amount (var-get current-commission-percentage)) percentage-basis-points)
)

;; Returns comprehensive marketplace statistics and status
(define-read-only (get-marketplace-statistics)
  {
    total-models: (var-get total-registered-models),
    total-volume: (var-get cumulative-trading-volume),
    commission-rate: (var-get current-commission-percentage),
    marketplace-active: (var-get is-marketplace-operational)
  }
)

;; Verifies if the caller is the contract administrator
(define-private (is-contract-administrator)
  (is-eq tx-sender contract-administrator)
)

;; Checks if the caller is the creator of a specific model
(define-private (is-model-owner (model-identifier uint))
  (match (get-model-by-id model-identifier)
    model-record (is-eq tx-sender (get model-owner model-record))
    false
  )
)

;; Validates that license duration falls within acceptable range
(define-private (is-valid-license-duration (duration-in-blocks uint))
  (and 
    (>= duration-in-blocks minimum-license-blocks) 
    (<= duration-in-blocks maximum-license-blocks))
)

;; Validates general string input for descriptions and content
(define-private (is-valid-long-string (input-string (string-ascii 256)))
  (and 
    (> (len input-string) u0) 
    (< (len input-string) u257)
    (is-eq (len input-string) (len (unwrap-panic (as-max-len? input-string u256))))
  )
)

;; Validates shorter string inputs like titles
(define-private (is-valid-short-string (input-string (string-ascii 64)))
  (and 
    (> (len input-string) u0) 
    (< (len input-string) u65)
    (is-eq (len input-string) (len (unwrap-panic (as-max-len? input-string u64))))
  )
)

;; Validates cryptographic hash format (SHA256 hex string)
(define-private (is-valid-hash-format (hash-string (string-ascii 64)))
  (and 
    (is-eq (len hash-string) u64)
    (> (len hash-string) u0)
  )
)

;; Validates version string format
(define-private (is-valid-version-string (version-string (string-ascii 16)))
  (and 
    (> (len version-string) u0) 
    (< (len version-string) u17)
    (is-eq (len version-string) (len (unwrap-panic (as-max-len? version-string u16))))
  )
)

;; Validates file size is within acceptable limits
(define-private (is-valid-file-size (size-in-bytes uint))
  (and (> size-in-bytes u0) (<= size-in-bytes maximum-model-filesize))
)

;; Validates accuracy score is within bounds
(define-private (is-valid-accuracy-score (accuracy-value uint))
  (<= accuracy-value maximum-accuracy-score)
)

;; Ensures model ID exists in the registry
(define-private (is-valid-model-identifier (model-identifier uint))
  (and 
    (> model-identifier u0) 
    (< model-identifier (var-get next-available-model-id))
  )
)

;; Updates financial metrics after a successful license purchase
(define-private (record-revenue-transaction (model-identifier uint) (revenue-amount uint))
  (let (
    (existing-metrics (default-to 
      { accumulated-revenue: u0, current-active-licenses: u0, collected-platform-fees: u0 }
      (get-model-financial-data model-identifier)))
    (platform-commission (calculate-platform-commission revenue-amount))
  )
    (map-set model-financial-metrics
      { model-identifier: model-identifier }
      {
        accumulated-revenue: (+ (get accumulated-revenue existing-metrics) revenue-amount),
        current-active-licenses: (+ (get current-active-licenses existing-metrics) u1),
        collected-platform-fees: (+ (get collected-platform-fees existing-metrics) platform-commission)
      }
    )
    (var-set cumulative-trading-volume (+ (var-get cumulative-trading-volume) revenue-amount))
  )
)

;; Registers a new AI model in the marketplace with full metadata
;; Parameters include title, description, pricing, duration, version, hash, size, and accuracy
(define-public (create-model-listing
    (model-title (string-ascii 64))
    (model-description (string-ascii 256))
    (license-price uint)
    (license-duration-blocks uint)
    (version-string (string-ascii 16))
    (content-hash (string-ascii 64))
    (file-size-bytes uint)
    (performance-accuracy uint))
  (let ((new-model-identifier (var-get next-available-model-id)))
    ;; Validate marketplace is operational
    (asserts! (var-get is-marketplace-operational) ERR-SERVICE-UNAVAILABLE)
    
    ;; Validate all input parameters meet requirements
    (asserts! (>= license-price minimum-model-price) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-license-duration license-duration-blocks) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-short-string model-title) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-long-string model-description) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-version-string version-string) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-hash-format content-hash) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-file-size file-size-bytes) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-accuracy-score performance-accuracy) ERR-INVALID-PARAMETERS)
    
    ;; Store model metadata in registry
    (map-set registered-ai-models
      { model-identifier: new-model-identifier }
      {
        model-owner: tx-sender,
        model-title: model-title,
        model-description: model-description,
        license-price: license-price,
        license-duration-blocks: license-duration-blocks,
        is-available: true,
        registration-block: block-height,
        total-purchases: u0
      }
    )
    
    ;; Store technical specifications separately
    (map-set model-technical-data
      { model-identifier: new-model-identifier }
      {
        version-string: version-string,
        content-hash: content-hash,
        file-size-bytes: file-size-bytes,
        performance-accuracy: performance-accuracy
      }
    )
    
    ;; Initialize financial tracking for the model
    (map-set model-financial-metrics
      { model-identifier: new-model-identifier }
      { accumulated-revenue: u0, current-active-licenses: u0, collected-platform-fees: u0 }
    )
    
    ;; Update global counters
    (var-set next-available-model-id (+ new-model-identifier u1))
    (var-set total-registered-models (+ (var-get total-registered-models) u1))
    
    (ok new-model-identifier)
  )
)

;; Purchases a new license for a registered AI model
;; Handles payment distribution between creator and platform
(define-public (purchase-model-license (model-identifier uint))
  (let (
    (model-record (unwrap! (get-model-by-id model-identifier) ERR-RESOURCE-NOT-FOUND))
    (total-license-cost (get license-price model-record))
    (platform-commission (calculate-platform-commission total-license-cost))
    (creator-payout (- total-license-cost platform-commission))
    (license-expiration (+ block-height (get license-duration-blocks model-record)))
  )
    ;; Validate marketplace and model availability
    (asserts! (var-get is-marketplace-operational) ERR-SERVICE-UNAVAILABLE)
    (asserts! (is-valid-model-identifier model-identifier) ERR-INVALID-PARAMETERS)
    (asserts! (get is-available model-record) ERR-SERVICE-UNAVAILABLE)
    
    ;; Prevent duplicate licenses and self-purchase
    (asserts! (not (is-license-currently-valid model-identifier tx-sender)) ERR-DUPLICATE-ENTRY)
    (asserts! (not (is-eq tx-sender (get model-owner model-record))) ERR-INVALID-PARAMETERS)
    
    ;; Execute payment transfers
    (try! (stx-transfer? creator-payout tx-sender (get model-owner model-record)))
    (try! (stx-transfer? platform-commission tx-sender contract-administrator))
    
    ;; Create license record for purchaser
    (map-set user-model-licenses
      { model-identifier: model-identifier, license-holder: tx-sender }
      {
        expiration-block: license-expiration,
        purchase-block: block-height,
        payment-amount: total-license-cost,
        is-active: true
      }
    )
    
    ;; Update model purchase statistics
    (map-set registered-ai-models
      { model-identifier: model-identifier }
      (merge model-record { total-purchases: (+ (get total-purchases model-record) u1) })
    )
    
    ;; Record financial transaction
    (record-revenue-transaction model-identifier total-license-cost)
    
    (ok license-expiration)
  )
)

;; Extends an existing license for the same model
;; Allows users to continue access without interruption
(define-public (extend-model-license (model-identifier uint))
  (let (
    (model-record (unwrap! (get-model-by-id model-identifier) ERR-RESOURCE-NOT-FOUND))
    (existing-license (unwrap! (get-user-license-info model-identifier tx-sender) ERR-RESOURCE-NOT-FOUND))
    (renewal-cost (get license-price model-record))
    (platform-commission (calculate-platform-commission renewal-cost))
    (creator-payout (- renewal-cost platform-commission))
    (new-expiration-block (+ block-height (get license-duration-blocks model-record)))
  )
    ;; Validate renewal eligibility
    (asserts! (var-get is-marketplace-operational) ERR-SERVICE-UNAVAILABLE)
    (asserts! (is-valid-model-identifier model-identifier) ERR-INVALID-PARAMETERS)
    (asserts! (get is-available model-record) ERR-SERVICE-UNAVAILABLE)
    (asserts! (get is-active existing-license) ERR-LICENSE-EXPIRED)
    
    ;; Process renewal payments
    (try! (stx-transfer? creator-payout tx-sender (get model-owner model-record)))
    (try! (stx-transfer? platform-commission tx-sender contract-administrator))
    
    ;; Update license expiration date
    (map-set user-model-licenses
      { model-identifier: model-identifier, license-holder: tx-sender }
      (merge existing-license { expiration-block: new-expiration-block })
    )
    
    ;; Record renewal transaction
    (record-revenue-transaction model-identifier renewal-cost)
    
    (ok new-expiration-block)
  )
)

;; Allows model creators to update listing information and pricing
;; Technical specifications cannot be changed to maintain integrity
(define-public (modify-model-listing
    (model-identifier uint)
    (updated-title (string-ascii 64))
    (updated-description (string-ascii 256))
    (updated-price uint))
  (let ((model-record (unwrap! (get-model-by-id model-identifier) ERR-RESOURCE-NOT-FOUND)))
    ;; Verify ownership and validate inputs
    (asserts! (is-model-owner model-identifier) ERR-ACCESS-DENIED)
    (asserts! (is-valid-model-identifier model-identifier) ERR-INVALID-PARAMETERS)
    (asserts! (>= updated-price minimum-model-price) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-short-string updated-title) ERR-INVALID-PARAMETERS)
    (asserts! (is-valid-long-string updated-description) ERR-INVALID-PARAMETERS)
    
    ;; Apply updates to model listing
    (map-set registered-ai-models
      { model-identifier: model-identifier }
      (merge model-record {
        model-title: updated-title,
        model-description: updated-description,
        license-price: updated-price
      })
    )
    
    (ok true)
  )
)

;; Toggles model availability status (active/inactive)
;; Allows creators to temporarily remove models from marketplace
(define-public (change-model-availability (model-identifier uint))
  (let ((model-record (unwrap! (get-model-by-id model-identifier) ERR-RESOURCE-NOT-FOUND)))
    (asserts! (is-model-owner model-identifier) ERR-ACCESS-DENIED)
    (asserts! (is-valid-model-identifier model-identifier) ERR-INVALID-PARAMETERS)
    
    (map-set registered-ai-models
      { model-identifier: model-identifier }
      (merge model-record { is-available: (not (get is-available model-record)) })
    )
    
    (ok (not (get is-available model-record)))
  )
)

;; Transfers an active license to another user for a fee
;; Enables secondary market for model access
(define-public (transfer-model-license (model-identifier uint) (new-license-holder principal))
  (let (
    (current-license (unwrap! (get-user-license-info model-identifier tx-sender) ERR-RESOURCE-NOT-FOUND))
  )
    ;; Validate transfer eligibility
    (asserts! (is-valid-model-identifier model-identifier) ERR-INVALID-PARAMETERS)
    (asserts! (get is-active current-license) ERR-LICENSE-EXPIRED)
    (asserts! (>= (get expiration-block current-license) block-height) ERR-LICENSE-EXPIRED)
    (asserts! (not (is-eq tx-sender new-license-holder)) ERR-INVALID-PARAMETERS)
    (asserts! (is-none (get-user-license-info model-identifier new-license-holder)) ERR-DUPLICATE-ENTRY)
    
    ;; Collect transfer fee
    (try! (stx-transfer? license-transfer-cost tx-sender contract-administrator))
    
    ;; Execute license transfer
    (map-delete user-model-licenses { model-identifier: model-identifier, license-holder: tx-sender })
    (map-set user-model-licenses 
      { model-identifier: model-identifier, license-holder: new-license-holder } 
      current-license)
    
    (ok true)
  )
)

;; Batch operation to check license status for multiple models
;; Useful for frontend dashboards and access control
(define-public (check-multiple-licenses (model-identifiers (list 5 uint)))
  (ok (map verify-single-license model-identifiers))
)

;; Helper function for batch license checking
(define-private (verify-single-license (model-identifier uint))
  {
    model-id: model-identifier,
    has-license: (is-license-currently-valid model-identifier tx-sender)
  }
)

;; Comprehensive analytics function returning all model data
;; Includes registration info, financials, specs, and performance metrics
(define-read-only (get-comprehensive-model-analytics (model-identifier uint))
  (let (
    (model-record (get-model-by-id model-identifier))
    (financial-data (get-model-financial-data model-identifier))
    (technical-specs (get-model-technical-specs model-identifier))
  )
    (if (and (is-some model-record) (is-some financial-data))
      (some {
        model-info: (unwrap-panic model-record),
        revenue-data: (unwrap-panic financial-data),
        technical-specs: technical-specs,
        avg-revenue-per-sale: (if (> (get total-purchases (unwrap-panic model-record)) u0)
                                (/ (get accumulated-revenue (unwrap-panic financial-data))
                                   (get total-purchases (unwrap-panic model-record)))
                                u0)
      })
      none
    )
  )
)

;; Governance function to adjust platform commission rate
;; Can only be called by contract administrator
(define-public (update-commission-rate (new-percentage uint))
  (begin
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-percentage maximum-platform-fee) ERR-INVALID-PARAMETERS)
    (var-set current-commission-percentage new-percentage)
    (ok true)
  )
)

;; Governance function to enable or disable marketplace operations
;; Emergency pause mechanism for platform maintenance
(define-public (toggle-marketplace-status)
  (begin
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-marketplace-operational (not (var-get is-marketplace-operational)))
    (ok (var-get is-marketplace-operational))
  )
)

;; Administrative function to forcibly disable problematic models
;; Used for content moderation or policy violations
(define-public (administrative-disable-model (model-identifier uint))
  (let ((model-record (unwrap! (get-model-by-id model-identifier) ERR-RESOURCE-NOT-FOUND)))
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-model-identifier model-identifier) ERR-INVALID-PARAMETERS)
    
    (map-set registered-ai-models
      { model-identifier: model-identifier }
      (merge model-record { is-available: false })
    )
    
    (ok true)
  )
)

;; Emergency withdrawal function for contract balance recovery
;; Should only be used in exceptional circumstances
(define-public (emergency-fund-withdrawal (withdrawal-amount uint))
  (begin
    (asserts! (is-contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-PARAMETERS)
    (try! (stx-transfer? withdrawal-amount (as-contract tx-sender) contract-administrator))
    (ok true)
  )
)

;; Comprehensive access validation function for authorization checks
;; Returns detailed access status for a user and model combination
(define-read-only (validate-user-access (model-identifier uint) (user-principal principal))
  (let (
    (model-record (get-model-by-id model-identifier))
    (user-is-creator (if (is-some model-record) 
                   (is-eq user-principal (get model-owner (unwrap-panic model-record))) 
                   false))
  )
    {
      model-exists: (is-some model-record),
      model-active: (if (is-some model-record) (get is-available (unwrap-panic model-record)) false),
      has-valid-license: (is-license-currently-valid model-identifier user-principal),
      is-creator: user-is-creator,
      access-granted: (or user-is-creator (is-license-currently-valid model-identifier user-principal))
    }
  )
)