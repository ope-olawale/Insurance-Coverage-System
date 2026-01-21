;; Insurance Coverage System
;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-claim (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-not-insured (err u103))
(define-constant err-invalid-params (err u104))
(define-constant max-coverage-limit u1000000000) ;; Maximum coverage amount
(define-constant max-policy-duration u52560) ;; Maximum policy duration (about 1 year in blocks)
(define-constant min-premium u1000) ;; Minimum premium amount
;; Data Maps
(define-map insurance-policies
    principal
    {
        coverage-limit: uint,
        premium: uint,
        expiry: uint
    })
(define-map claim-submissions
    principal
    {
        claim-amount: uint, 
        approved: bool
    })
;; Variables
(define-data-var reserve-fund uint u0)
;; Admin Functions
(define-public (create-policy (coverage-limit uint) (premium uint) (duration uint))
    (let ((expiry (+ block-height duration)))
        (begin
            (asserts! (is-eq tx-sender contract-owner) err-owner-only)
            (asserts! (<= coverage-limit max-coverage-limit) err-invalid-params)
            (asserts! (>= premium min-premium) err-invalid-params)
            (asserts! (<= duration max-policy-duration) err-invalid-params)
            (map-set insurance-policies tx-sender
                {
                    coverage-limit: coverage-limit,
                    premium: premium,
                    expiry: expiry
                })
            (ok true))))
;; User Functions
(define-public (purchase-coverage (coverage-limit uint) (duration uint))
    (let 
        ((policy-premium (* coverage-limit (/ u1 u100) duration))
         (expiry (+ block-height duration)))
        (begin
            (asserts! (<= coverage-limit max-coverage-limit) err-invalid-params)
            (asserts! (<= duration max-policy-duration) err-invalid-params)
            (asserts! (>= policy-premium min-premium) err-invalid-params)
            
            ;; Safe arithmetic operations with checks
            (asserts! (>= (+ (var-get reserve-fund) policy-premium) 
                         (var-get reserve-fund)) 
                     err-invalid-params)
            
            (try! (stx-transfer? policy-premium tx-sender (as-contract tx-sender)))
            (var-set reserve-fund (+ (var-get reserve-fund) policy-premium))
            (map-set insurance-policies tx-sender
                {
                    coverage-limit: coverage-limit,
                    premium: policy-premium,
                    expiry: expiry
                })
            (ok true))))
(define-public (file-claim (claim-amount uint))
    (let 
        ((policy (unwrap! (map-get? insurance-policies tx-sender) (err err-not-insured))))
        (begin
            (asserts! (<= claim-amount (get coverage-limit policy)) (err err-invalid-claim))
            (asserts! (is-ok (as-contract (stx-transfer? claim-amount tx-sender tx-sender))) (err err-insufficient-balance))
            (var-set reserve-fund (- (var-get reserve-fund) claim-amount))
            (map-set claim-submissions tx-sender
                {
                    claim-amount: claim-amount,
                    approved: true
                })
            (ok true))))
;; Read-Only Functions
(define-read-only (get-policy-details (policyholder principal))
    (map-get? insurance-policies policyholder))
(define-read-only (get-claim-details (claimant principal))
    (map-get? claim-submissions claimant))
(define-read-only (get-fund-balance)
    (var-get reserve-fund))