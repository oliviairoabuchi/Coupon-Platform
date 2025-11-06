;; Digital Promotional Voucher System Smart Contract
;; 
;; Comprehensive blockchain-based solution for creating, managing, and tracking
;; promotional discount vouchers with advanced features including percentage and
;; fixed-value discounts, temporal validity controls, usage restrictions, access
;; permissions, minimum purchase thresholds, and complete audit capabilities for
;; business analytics and compliance reporting.

;; Authorization and validation error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-VOUCHER-CODE-NOT-FOUND (err u101))
(define-constant ERR-CAMPAIGN-TIME-EXPIRED (err u102))
(define-constant ERR-REDEMPTION-LIMIT-EXCEEDED (err u103))
(define-constant ERR-INVALID-INPUT-PARAMETERS (err u104))
(define-constant ERR-DUPLICATE-VOUCHER-CODE (err u105))
(define-constant ERR-PERMISSION-DENIED (err u106))
(define-constant ERR-CAMPAIGN-NOT-ACTIVE (err u107))
(define-constant ERR-PURCHASE-THRESHOLD-NOT-MET (err u108))

;; Discount calculation type identifiers
(define-constant discount-percentage-type u0)
(define-constant discount-fixed-amount-type u1)

;; Business logic constraints
(define-constant unlimited-redemptions u0)
(define-constant minimum-discount-value u0)
(define-constant maximum-percentage-discount u100)
(define-constant batch-operation-limit u200)

;; Platform-wide administrative state
(define-data-var platform-administrator principal tx-sender)
(define-data-var total-vouchers-issued uint u0)
(define-data-var total-successful-redemptions uint u0)

;; Core voucher campaign configuration data
(define-map promotional-campaigns
  { voucher-code: (string-ascii 32) }
  {
    discount-value: uint,
    expiration-block-height: uint,
    maximum-redemption-count: uint,
    current-redemption-count: uint,
    minimum-purchase-amount: uint,
    campaign-active-status: bool,
    discount-calculation-type: uint,
    campaign-start-block: uint,
    campaign-creator: principal
  }
)

;; Individual user redemption tracking per campaign
(define-map customer-usage-history
  { customer-wallet: principal, voucher-code: (string-ascii 32) }
  { 
    total-redemptions-by-user: uint,
    initial-redemption-block: uint,
    most-recent-redemption-block: uint
  }
)

;; Granular access permission management
(define-map campaign-access-permissions
  { voucher-code: (string-ascii 32), authorized-user: principal }
  { 
    access-granted: bool,
    permission-grant-block: uint,
    permission-granted-by: principal
  }
)

;; Comprehensive administrative activity tracking
(define-map platform-audit-trail
  { audit-block-height: uint, acting-administrator: principal }
  {
    administrative-action: (string-ascii 25),
    affected-voucher-code: (string-ascii 32),
    action-timestamp-block: uint
  }
)

;; Check if voucher code exists in system registry
(define-private (validate-voucher-existence (voucher-code (string-ascii 32)))
  (is-some (map-get? promotional-campaigns {voucher-code: voucher-code}))
)

;; Verify discount type is within acceptable values
(define-private (validate-discount-type (type-identifier uint))
  (or (is-eq type-identifier discount-percentage-type) 
      (is-eq type-identifier discount-fixed-amount-type))
)

;; Confirm discount value falls within valid range for type
(define-private (validate-discount-amount (type-identifier uint) (discount-value uint))
  (if (is-eq type-identifier discount-percentage-type)
    (and (<= discount-value maximum-percentage-discount) 
         (> discount-value minimum-discount-value))
    (> discount-value minimum-discount-value)
  )
)

;; Ensure campaign duration is a positive value
(define-private (validate-campaign-duration (duration-in-blocks uint))
  (> duration-in-blocks u0)
)

;; Verify usage limit is valid (zero for unlimited or positive)
(define-private (validate-redemption-limit (limit-value uint))
  (>= limit-value unlimited-redemptions)
)

;; Check minimum purchase requirement is non-negative
(define-private (validate-purchase-threshold (threshold-amount uint))
  (>= threshold-amount u0)
)

;; Validate principal address is properly formatted
(define-private (validate-principal-address (wallet-address principal))
  (not (is-eq wallet-address 'SP000000000000000000002Q6VF78))
)

;; Verify voucher code meets format requirements
(define-private (validate-code-structure (voucher-code (string-ascii 32)))
  (and (> (len voucher-code) u0) (<= (len voucher-code) u32))
)

;; Initialize new promotional voucher campaign
(define-public (initialize-campaign 
    (voucher-code (string-ascii 32))
    (type-identifier uint)
    (discount-value uint)
    (duration-in-blocks uint)
    (redemption-limit uint)
    (purchase-threshold uint))
  (begin
    ;; Verify caller has administrative privileges
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Perform comprehensive input validation
    (asserts! (validate-code-structure voucher-code) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-discount-type type-identifier) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-discount-amount type-identifier discount-value) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-campaign-duration duration-in-blocks) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-redemption-limit redemption-limit) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-purchase-threshold purchase-threshold) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Prevent duplicate voucher code registration
    (asserts! (not (validate-voucher-existence voucher-code)) ERR-DUPLICATE-VOUCHER-CODE)
    
    ;; Calculate final expiration block
    (let ((expiration-block (+ block-height duration-in-blocks)))
      
      ;; Register campaign configuration
      (map-set promotional-campaigns
        {voucher-code: voucher-code}
        {
          discount-value: discount-value,
          expiration-block-height: expiration-block,
          maximum-redemption-count: redemption-limit,
          current-redemption-count: u0,
          minimum-purchase-amount: purchase-threshold,
          campaign-active-status: true,
          discount-calculation-type: type-identifier,
          campaign-start-block: block-height,
          campaign-creator: tx-sender
        }
      )
      
      ;; Update global campaign counter
      (var-set total-vouchers-issued (+ (var-get total-vouchers-issued) u1))
      
      ;; Record administrative action
      (map-set platform-audit-trail
        {audit-block-height: block-height, acting-administrator: tx-sender}
        {
          administrative-action: "VOUCHER-CREATED",
          affected-voucher-code: voucher-code,
          action-timestamp-block: block-height
        }
      )
      
      (ok true)
    )
  )
)

;; Modify user access permissions for specific campaign
(define-public (modify-access-permissions 
    (voucher-code (string-ascii 32))
    (target-user principal)
    (grant-permission bool))
  (begin
    ;; Verify administrative authorization
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate input parameters
    (asserts! (validate-principal-address target-user) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    ;; Update permission record
    (map-set campaign-access-permissions
      {voucher-code: voucher-code, authorized-user: target-user}
      {
        access-granted: grant-permission,
        permission-grant-block: block-height,
        permission-granted-by: tx-sender
      }
    )
    
    ;; Log permission modification
    (map-set platform-audit-trail
      {audit-block-height: block-height, acting-administrator: tx-sender}
      {
        administrative-action: "ACCESS-MODIFIED",
        affected-voucher-code: voucher-code,
        action-timestamp-block: block-height
      }
    )
    
    (ok true)
  )
)

;; Suspend active campaign from accepting redemptions
(define-public (suspend-campaign (voucher-code (string-ascii 32)))
  (begin
    ;; Verify administrative privileges
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Confirm campaign exists
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    (let ((campaign-config (unwrap! (map-get? promotional-campaigns {voucher-code: voucher-code}) ERR-VOUCHER-CODE-NOT-FOUND)))
      ;; Update campaign status to inactive
      (map-set promotional-campaigns
        {voucher-code: voucher-code}
        (merge campaign-config {campaign-active-status: false})
      )
      
      ;; Record suspension action
      (map-set platform-audit-trail
        {audit-block-height: block-height, acting-administrator: tx-sender}
        {
          administrative-action: "VOUCHER-DEACTIVATED",
          affected-voucher-code: voucher-code,
          action-timestamp-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Resume suspended campaign for redemptions
(define-public (resume-campaign (voucher-code (string-ascii 32)))
  (begin
    ;; Verify administrative authority
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate campaign existence
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    (let ((campaign-config (unwrap! (map-get? promotional-campaigns {voucher-code: voucher-code}) ERR-VOUCHER-CODE-NOT-FOUND)))
      ;; Reactivate campaign status
      (map-set promotional-campaigns
        {voucher-code: voucher-code}
        (merge campaign-config {campaign-active-status: true})
      )
      
      ;; Log reactivation event
      (map-set platform-audit-trail
        {audit-block-height: block-height, acting-administrator: tx-sender}
        {
          administrative-action: "VOUCHER-REACTIVATED",
          affected-voucher-code: voucher-code,
          action-timestamp-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Clear redemption counter for campaign
(define-public (clear-redemption-counter (voucher-code (string-ascii 32)))
  (begin
    ;; Ensure administrative permissions
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Verify campaign registration
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    (let ((campaign-config (unwrap! (map-get? promotional-campaigns {voucher-code: voucher-code}) ERR-VOUCHER-CODE-NOT-FOUND)))
      ;; Reset usage counter to zero
      (map-set promotional-campaigns
        {voucher-code: voucher-code}
        (merge campaign-config {current-redemption-count: u0})
      )
      
      ;; Record counter reset
      (map-set platform-audit-trail
        {audit-block-height: block-height, acting-administrator: tx-sender}
        {
          administrative-action: "COUNTER-RESET",
          affected-voucher-code: voucher-code,
          action-timestamp-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Extend campaign validity period
(define-public (prolong-campaign-duration (voucher-code (string-ascii 32)) (extension-blocks uint))
  (begin
    ;; Verify administrative access
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate extension parameters
    (asserts! (> extension-blocks u0) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    (let ((campaign-config (unwrap! (map-get? promotional-campaigns {voucher-code: voucher-code}) ERR-VOUCHER-CODE-NOT-FOUND)))
      ;; Calculate new expiration block
      (map-set promotional-campaigns
        {voucher-code: voucher-code}
        (merge campaign-config {expiration-block-height: (+ (get expiration-block-height campaign-config) extension-blocks)})
      )
      
      ;; Log duration extension
      (map-set platform-audit-trail
        {audit-block-height: block-height, acting-administrator: tx-sender}
        {
          administrative-action: "EXPIRATION-EXTENDED",
          affected-voucher-code: voucher-code,
          action-timestamp-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Adjust minimum purchase requirement
(define-public (adjust-purchase-threshold (voucher-code (string-ascii 32)) (new-threshold uint))
  (begin
    ;; Confirm administrative rights
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate threshold value
    (asserts! (validate-purchase-threshold new-threshold) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    (let ((campaign-config (unwrap! (map-get? promotional-campaigns {voucher-code: voucher-code}) ERR-VOUCHER-CODE-NOT-FOUND)))
      ;; Update purchase minimum
      (map-set promotional-campaigns
        {voucher-code: voucher-code}
        (merge campaign-config {minimum-purchase-amount: new-threshold})
      )
      
      ;; Record threshold change
      (map-set platform-audit-trail
        {audit-block-height: block-height, acting-administrator: tx-sender}
        {
          administrative-action: "MIN-PURCHASE-UPDATED",
          affected-voucher-code: voucher-code,
          action-timestamp-block: block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Transfer platform administration to new owner
(define-public (delegate-platform-control (new-administrator principal))
  (begin
    ;; Verify current ownership
    (asserts! (is-eq tx-sender (var-get platform-administrator)) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate new administrator address
    (asserts! (validate-principal-address new-administrator) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Update platform administrator
    (var-set platform-administrator new-administrator)
    
    ;; Log ownership transfer
    (map-set platform-audit-trail
      {audit-block-height: block-height, acting-administrator: tx-sender}
      {
        administrative-action: "OWNERSHIP-TRANSFERRED",
        affected-voucher-code: "",
        action-timestamp-block: block-height
      }
    )
    
    (ok true)
  )
)

;; Process voucher redemption and calculate discount
(define-public (process-voucher-redemption (voucher-code (string-ascii 32)) (transaction-amount uint))
  (begin
    ;; Verify transaction amount is valid
    (asserts! (> transaction-amount u0) ERR-INVALID-INPUT-PARAMETERS)
    (asserts! (validate-voucher-existence voucher-code) ERR-VOUCHER-CODE-NOT-FOUND)
    
    (let (
      (campaign-config (unwrap! (map-get? promotional-campaigns {voucher-code: voucher-code}) ERR-VOUCHER-CODE-NOT-FOUND))
      (calculation-type (get discount-calculation-type campaign-config))
      (configured-discount-value (get discount-value campaign-config))
      (campaign-expiration (get expiration-block-height campaign-config))
      (redemption-cap (get maximum-redemption-count campaign-config))
      (current-usage (get current-redemption-count campaign-config))
      (purchase-minimum (get minimum-purchase-amount campaign-config))
      (active-status (get campaign-active-status campaign-config))
      (customer-history (default-to 
        {total-redemptions-by-user: u0, initial-redemption-block: u0, most-recent-redemption-block: u0} 
        (map-get? customer-usage-history {customer-wallet: tx-sender, voucher-code: voucher-code})))
      (customer-redemption-count (get total-redemptions-by-user customer-history))
    )
      (begin
        ;; Validate campaign eligibility
        (asserts! active-status ERR-CAMPAIGN-NOT-ACTIVE)
        (asserts! (< block-height campaign-expiration) ERR-CAMPAIGN-TIME-EXPIRED)
        (asserts! (or (is-eq redemption-cap unlimited-redemptions) 
                     (< current-usage redemption-cap)) ERR-REDEMPTION-LIMIT-EXCEEDED)
        (asserts! (>= transaction-amount purchase-minimum) ERR-PURCHASE-THRESHOLD-NOT-MET)
        
        ;; Verify user access permissions if configured
        (let ((permission-record (map-get? campaign-access-permissions {voucher-code: voucher-code, authorized-user: tx-sender})))
          (if (is-some permission-record)
            (asserts! (get access-granted (default-to {access-granted: false, permission-grant-block: u0, permission-granted-by: tx-sender} permission-record)) ERR-PERMISSION-DENIED)
            true
          )
        )
        
        ;; Calculate final discount amount
        (let ((applied-discount 
          (if (is-eq calculation-type discount-percentage-type)
            ;; Percentage-based discount calculation
            (/ (* transaction-amount configured-discount-value) u100)
            ;; Fixed-amount discount with cap
            (if (> configured-discount-value transaction-amount) 
                transaction-amount 
                configured-discount-value)
          )))
          
          ;; Increment campaign usage counter
          (map-set promotional-campaigns
            {voucher-code: voucher-code}
            (merge campaign-config {current-redemption-count: (+ current-usage u1)})
          )
          
          ;; Update customer redemption history
          (map-set customer-usage-history
            {customer-wallet: tx-sender, voucher-code: voucher-code}
            {
              total-redemptions-by-user: (+ customer-redemption-count u1),
              initial-redemption-block: (if (is-eq customer-redemption-count u0) block-height (get initial-redemption-block customer-history)),
              most-recent-redemption-block: block-height
            }
          )
          
          ;; Update platform-wide redemption counter
          (var-set total-successful-redemptions (+ (var-get total-successful-redemptions) u1))
          
          ;; Return calculated discount value
          (ok applied-discount)
        )
      )
    )
  )
)

;; Retrieve comprehensive campaign analytics
(define-read-only (fetch-campaign-analytics (voucher-code (string-ascii 32)))
  (match (map-get? promotional-campaigns {voucher-code: voucher-code})
    campaign-config 
    (ok {
      voucher-code: voucher-code,
      discount-calculation-type: (get discount-calculation-type campaign-config),
      discount-value: (get discount-value campaign-config),
      expiration-block-height: (get expiration-block-height campaign-config),
      maximum-redemption-count: (get maximum-redemption-count campaign-config),
      current-redemption-count: (get current-redemption-count campaign-config),
      minimum-purchase-amount: (get minimum-purchase-amount campaign-config),
      campaign-active-status: (get campaign-active-status campaign-config),
      campaign-start-block: (get campaign-start-block campaign-config),
      campaign-creator: (get campaign-creator campaign-config),
      remaining-blocks-until-expiry: (- (get expiration-block-height campaign-config) block-height),
      redemption-utilization-percentage: (if (is-eq (get maximum-redemption-count campaign-config) unlimited-redemptions)
                          u0
                          (/ (* (get current-redemption-count campaign-config) u100) (get maximum-redemption-count campaign-config)))
    })
    ERR-VOUCHER-CODE-NOT-FOUND
  )
)

;; Verify customer eligibility for redemption
(define-read-only (verify-customer-eligibility (voucher-code (string-ascii 32)) (customer-wallet principal) (transaction-amount uint))
  (begin
    ;; Validate customer address format
    (asserts! (validate-principal-address customer-wallet) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Execute eligibility verification
    (match (map-get? promotional-campaigns {voucher-code: voucher-code})
      campaign-config 
      (let (
        (active-status (get campaign-active-status campaign-config))
        (campaign-expiration (get expiration-block-height campaign-config))
        (redemption-cap (get maximum-redemption-count campaign-config))
        (current-usage (get current-redemption-count campaign-config))
        (purchase-minimum (get minimum-purchase-amount campaign-config))
        (customer-history (default-to 
          {total-redemptions-by-user: u0, initial-redemption-block: u0, most-recent-redemption-block: u0} 
          (map-get? customer-usage-history {customer-wallet: customer-wallet, voucher-code: voucher-code})))
        (permission-record (map-get? campaign-access-permissions {voucher-code: voucher-code, authorized-user: customer-wallet}))
      )
        ;; Return comprehensive eligibility status
        (ok {
          eligible-for-redemption: (and 
            active-status
            (< block-height campaign-expiration)
            (or (is-eq redemption-cap unlimited-redemptions) (< current-usage redemption-cap))
            (>= transaction-amount purchase-minimum)
            (if (is-some permission-record)
              (get access-granted (default-to {access-granted: false, permission-grant-block: u0, permission-granted-by: tx-sender} permission-record))
              true
            )
          ),
          campaign-active: active-status,
          campaign-expired: (>= block-height campaign-expiration),
          redemption-limit-reached: (and (> redemption-cap unlimited-redemptions) (>= current-usage redemption-cap)),
          purchase-threshold-met: (>= transaction-amount purchase-minimum),
          customer-has-access: (if (is-some permission-record)
                        (get access-granted (default-to {access-granted: false, permission-grant-block: u0, permission-granted-by: tx-sender} permission-record))
                        true),
          customer-total-redemptions: (get total-redemptions-by-user customer-history)
        })
      )
      (ok {
        eligible-for-redemption: false,
        campaign-active: false,
        campaign-expired: true,
        redemption-limit-reached: true,
        purchase-threshold-met: false,
        customer-has-access: false,
        customer-total-redemptions: u0
      })
    )
  )
)

;; Retrieve customer redemption history
(define-read-only (fetch-customer-history (voucher-code (string-ascii 32)) (customer-wallet principal))
  (begin
    ;; Validate customer address
    (asserts! (validate-principal-address customer-wallet) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Return customer usage record
    (ok (default-to 
          {total-redemptions-by-user: u0, initial-redemption-block: u0, most-recent-redemption-block: u0}
          (map-get? customer-usage-history {customer-wallet: customer-wallet, voucher-code: voucher-code})
        ))
  )
)

;; Calculate discount preview without redemption
(define-read-only (calculate-discount-preview (voucher-code (string-ascii 32)) (transaction-amount uint))
  (begin
    ;; Validate transaction amount
    (asserts! (> transaction-amount u0) ERR-INVALID-INPUT-PARAMETERS)
    
    ;; Compute discount preview
    (match (map-get? promotional-campaigns {voucher-code: voucher-code})
      campaign-config
      (let (
        (calculation-type (get discount-calculation-type campaign-config))
        (configured-discount-value (get discount-value campaign-config))
        (purchase-minimum (get minimum-purchase-amount campaign-config))
      )
        (ok {
          calculated-discount-amount: (if (is-eq calculation-type discount-percentage-type)
                            ;; Percentage calculation
                            (/ (* transaction-amount configured-discount-value) u100)
                            ;; Fixed amount calculation
                            (if (> configured-discount-value transaction-amount) 
                                transaction-amount 
                                configured-discount-value)),
          final-transaction-price: (- transaction-amount 
                        (if (is-eq calculation-type discount-percentage-type)
                          (/ (* transaction-amount configured-discount-value) u100)
                          (if (> configured-discount-value transaction-amount) 
                              transaction-amount 
                              configured-discount-value))),
          minimum-threshold-met: (>= transaction-amount purchase-minimum),
          effective-discount-percentage: (if (is-eq calculation-type discount-percentage-type)
                                 configured-discount-value
                                 (/ (* (if (> configured-discount-value transaction-amount) 
                                           transaction-amount 
                                           configured-discount-value) u100) transaction-amount))
        })
      )
      ERR-VOUCHER-CODE-NOT-FOUND
    )
  )
)

;; Retrieve platform-wide statistics
(define-read-only (fetch-platform-statistics)
  (ok {
    current-administrator: (var-get platform-administrator),
    total-campaigns-created: (var-get total-vouchers-issued),
    total-redemptions-processed: (var-get total-successful-redemptions),
    current-block-height: block-height
  })
)

;; Retrieve audit trail entry
(define-read-only (fetch-audit-record (audit-block-height uint) (acting-administrator principal))
  (ok (map-get? platform-audit-trail {audit-block-height: audit-block-height, acting-administrator: acting-administrator}))
)