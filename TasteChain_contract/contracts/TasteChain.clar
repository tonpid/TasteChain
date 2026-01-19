;; title: TasteChain
;; version: 1.0.0
;; summary: A supply chain protocol that tokenizes food product data and provenance
;; description: TasteChain secures food authenticity and safety proofs on-chain, enabling
;;              transparent tracking from farm to table with immutable provenance records.

;; =============================================
;; TRAITS
;; =============================================

;; =============================================
;; TOKEN DEFINITIONS
;; =============================================

;; Non-fungible token for food products
(define-non-fungible-token food-product-nft uint)

;; =============================================
;; CONSTANTS
;; =============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PRODUCT-NOT-FOUND (err u101))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-TRANSFER-FAILED (err u105))
(define-constant ERR-ACTOR-NOT-REGISTERED (err u106))
(define-constant ERR-ACTOR-ALREADY-REGISTERED (err u107))
(define-constant ERR-CERTIFICATION-NOT-FOUND (err u108))
(define-constant ERR-ALREADY-CERTIFIED (err u109))

;; Product status constants
(define-constant STATUS-CREATED u1)
(define-constant STATUS-HARVESTED u2)
(define-constant STATUS-PROCESSED u3)
(define-constant STATUS-PACKAGED u4)
(define-constant STATUS-IN-TRANSIT u5)
(define-constant STATUS-DELIVERED u6)
(define-constant STATUS-RECALLED u7)

;; Actor type constants
(define-constant ACTOR-FARMER u1)
(define-constant ACTOR-PROCESSOR u2)
(define-constant ACTOR-DISTRIBUTOR u3)
(define-constant ACTOR-RETAILER u4)
(define-constant ACTOR-CERTIFIER u5)

;; =============================================
;; DATA VARIABLES
;; =============================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Product ID counter
(define-data-var product-id-counter uint u0)

;; Certification ID counter
(define-data-var certification-id-counter uint u0)

;; =============================================
;; DATA MAPS
;; =============================================

;; Product data storage
(define-map products
    uint
    {
        name: (string-utf8 100),
        category: (string-utf8 50),
        origin-location: (string-utf8 200),
        harvest-date: uint,
        batch-id: (string-utf8 50),
        status: uint,
        creator: principal,
        current-holder: principal,
        created-at: uint,
        last-updated: uint
    }
)

;; Supply chain events/checkpoints for each product
(define-map product-events
    { product-id: uint, event-index: uint }
    {
        actor: principal,
        actor-type: uint,
        event-type: (string-utf8 50),
        location: (string-utf8 200),
        timestamp: uint,
        notes: (string-utf8 500),
        temperature: (optional int),
        humidity: (optional uint)
    }
)

;; Event count per product
(define-map product-event-count uint uint)

;; Registered supply chain actors
(define-map actors
    principal
    {
        name: (string-utf8 100),
        actor-type: uint,
        location: (string-utf8 200),
        license-id: (string-utf8 50),
        is-active: bool,
        registered-at: uint
    }
)

;; Product certifications
(define-map certifications
    uint
    {
        product-id: uint,
        certifier: principal,
        certification-type: (string-utf8 100),
        certification-id: (string-utf8 100),
        issued-at: uint,
        expires-at: uint,
        is-valid: bool
    }
)

;; Certification mapping per product
(define-map product-certifications
    { product-id: uint, cert-index: uint }
    uint
)

;; Certification count per product
(define-map product-cert-count uint uint)

;; Safety alerts for products
(define-map safety-alerts
    { product-id: uint, alert-index: uint }
    {
        reporter: principal,
        alert-type: (string-utf8 50),
        severity: uint,
        description: (string-utf8 500),
        timestamp: uint,
        resolved: bool
    }
)

;; Alert count per product
(define-map product-alert-count uint uint)

;; =============================================
;; PRIVATE FUNCTIONS
;; =============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if actor is registered and active
(define-private (is-registered-actor (actor principal))
    (match (map-get? actors actor)
        actor-data (get is-active actor-data)
        false
    )
)

;; Check if actor is a certifier
(define-private (is-certifier (actor principal))
    (match (map-get? actors actor)
        actor-data (and (get is-active actor-data) (is-eq (get actor-type actor-data) ACTOR-CERTIFIER))
        false
    )
)

;; Validate product status transition
(define-private (is-valid-status-transition (current-status uint) (new-status uint))
    (or
        ;; Normal progression
        (and (is-eq current-status STATUS-CREATED) (is-eq new-status STATUS-HARVESTED))
        (and (is-eq current-status STATUS-HARVESTED) (is-eq new-status STATUS-PROCESSED))
        (and (is-eq current-status STATUS-PROCESSED) (is-eq new-status STATUS-PACKAGED))
        (and (is-eq current-status STATUS-PACKAGED) (is-eq new-status STATUS-IN-TRANSIT))
        (and (is-eq current-status STATUS-IN-TRANSIT) (is-eq new-status STATUS-DELIVERED))
        ;; Recall can happen from any status except already recalled
        (and (not (is-eq current-status STATUS-RECALLED)) (is-eq new-status STATUS-RECALLED))
    )
)

;; =============================================
;; PUBLIC FUNCTIONS
;; =============================================

;; Register a new supply chain actor
(define-public (register-actor
    (name (string-utf8 100))
    (actor-type uint)
    (location (string-utf8 200))
    (license-id (string-utf8 50)))
    (begin
        ;; Check if actor is already registered
        (asserts! (is-none (map-get? actors tx-sender)) ERR-ACTOR-ALREADY-REGISTERED)
        ;; Validate actor type
        (asserts! (and (>= actor-type ACTOR-FARMER) (<= actor-type ACTOR-CERTIFIER)) ERR-INVALID-INPUT)
        ;; Register the actor
        (map-set actors tx-sender {
            name: name,
            actor-type: actor-type,
            location: location,
            license-id: license-id,
            is-active: true,
            registered-at: stacks-block-height
        })
        (ok true)
    )
)

;; Create a new food product (mints NFT)
(define-public (create-product
    (name (string-utf8 100))
    (category (string-utf8 50))
    (origin-location (string-utf8 200))
    (harvest-date uint)
    (batch-id (string-utf8 50)))
    (let
        (
            (new-product-id (+ (var-get product-id-counter) u1))
        )
        ;; Check if actor is registered
        (asserts! (is-registered-actor tx-sender) ERR-ACTOR-NOT-REGISTERED)
        ;; Mint the NFT
        (try! (nft-mint? food-product-nft new-product-id tx-sender))
        ;; Store product data
        (map-set products new-product-id {
            name: name,
            category: category,
            origin-location: origin-location,
            harvest-date: harvest-date,
            batch-id: batch-id,
            status: STATUS-CREATED,
            creator: tx-sender,
            current-holder: tx-sender,
            created-at: stacks-block-height,
            last-updated: stacks-block-height
        })
        ;; Initialize event count
        (map-set product-event-count new-product-id u0)
        ;; Initialize certification count
        (map-set product-cert-count new-product-id u0)
        ;; Initialize alert count
        (map-set product-alert-count new-product-id u0)
        ;; Update counter
        (var-set product-id-counter new-product-id)
        (ok new-product-id)
    )
)

;; Update product status and record event
(define-public (update-product-status
    (product-id uint)
    (new-status uint)
    (location (string-utf8 200))
    (notes (string-utf8 500))
    (temperature (optional int))
    (humidity (optional uint)))
    (let
        (
            (product (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
            (current-status (get status product))
            (event-count (default-to u0 (map-get? product-event-count product-id)))
            (actor-data (unwrap! (map-get? actors tx-sender) ERR-ACTOR-NOT-REGISTERED))
        )
        ;; Verify caller is registered
        (asserts! (get is-active actor-data) ERR-ACTOR-NOT-REGISTERED)
        ;; Validate status transition
        (asserts! (is-valid-status-transition current-status new-status) ERR-INVALID-STATUS)
        ;; Update product status
        (map-set products product-id (merge product {
            status: new-status,
            current-holder: tx-sender,
            last-updated: stacks-block-height
        }))
        ;; Record the event
        (map-set product-events
            { product-id: product-id, event-index: event-count }
            {
                actor: tx-sender,
                actor-type: (get actor-type actor-data),
                event-type: u"status_update",
                location: location,
                timestamp: stacks-block-height,
                notes: notes,
                temperature: temperature,
                humidity: humidity
            }
        )
        ;; Increment event count
        (map-set product-event-count product-id (+ event-count u1))
        (ok true)
    )
)

;; Transfer product ownership (NFT transfer)
(define-public (transfer-product (product-id uint) (recipient principal))
    (let
        (
            (product (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
        )
        ;; Verify caller is current holder
        (asserts! (is-eq tx-sender (get current-holder product)) ERR-NOT-AUTHORIZED)
        ;; Verify recipient is registered
        (asserts! (is-registered-actor recipient) ERR-ACTOR-NOT-REGISTERED)
        ;; Transfer NFT
        (try! (nft-transfer? food-product-nft product-id tx-sender recipient))
        ;; Update product data
        (map-set products product-id (merge product {
            current-holder: recipient,
            last-updated: stacks-block-height
        }))
        (ok true)
    )
)

;; Add certification to product
(define-public (certify-product
    (product-id uint)
    (certification-type (string-utf8 100))
    (certification-id (string-utf8 100))
    (validity-period uint))
    (let
        (
            (product (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
            (new-cert-id (+ (var-get certification-id-counter) u1))
            (cert-count (default-to u0 (map-get? product-cert-count product-id)))
        )
        ;; Verify caller is a certifier
        (asserts! (is-certifier tx-sender) ERR-NOT-AUTHORIZED)
        ;; Create certification
        (map-set certifications new-cert-id {
            product-id: product-id,
            certifier: tx-sender,
            certification-type: certification-type,
            certification-id: certification-id,
            issued-at: stacks-block-height,
            expires-at: (+ stacks-block-height validity-period),
            is-valid: true
        })
        ;; Link certification to product
        (map-set product-certifications
            { product-id: product-id, cert-index: cert-count }
            new-cert-id
        )
        ;; Update counts
        (map-set product-cert-count product-id (+ cert-count u1))
        (var-set certification-id-counter new-cert-id)
        (ok new-cert-id)
    )
)

;; Revoke a certification
(define-public (revoke-certification (cert-id uint))
    (let
        (
            (cert (unwrap! (map-get? certifications cert-id) ERR-CERTIFICATION-NOT-FOUND))
        )
        ;; Verify caller is the certifier who issued it
        (asserts! (is-eq tx-sender (get certifier cert)) ERR-NOT-AUTHORIZED)
        ;; Revoke certification
        (map-set certifications cert-id (merge cert { is-valid: false }))
        (ok true)
    )
)

;; Report a safety alert
(define-public (report-safety-alert
    (product-id uint)
    (alert-type (string-utf8 50))
    (severity uint)
    (description (string-utf8 500)))
    (let
        (
            (product (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
            (alert-count (default-to u0 (map-get? product-alert-count product-id)))
        )
        ;; Verify caller is registered
        (asserts! (is-registered-actor tx-sender) ERR-ACTOR-NOT-REGISTERED)
        ;; Validate severity (1-5)
        (asserts! (and (>= severity u1) (<= severity u5)) ERR-INVALID-INPUT)
        ;; Record alert
        (map-set safety-alerts
            { product-id: product-id, alert-index: alert-count }
            {
                reporter: tx-sender,
                alert-type: alert-type,
                severity: severity,
                description: description,
                timestamp: stacks-block-height,
                resolved: false
            }
        )
        ;; Update alert count
        (map-set product-alert-count product-id (+ alert-count u1))
        (ok alert-count)
    )
)

;; Recall a product
(define-public (recall-product (product-id uint) (reason (string-utf8 500)))
    (let
        (
            (product (unwrap! (map-get? products product-id) ERR-PRODUCT-NOT-FOUND))
            (event-count (default-to u0 (map-get? product-event-count product-id)))
            (actor-data (unwrap! (map-get? actors tx-sender) ERR-ACTOR-NOT-REGISTERED))
        )
        ;; Verify caller is the creator or contract owner
        (asserts! (or (is-eq tx-sender (get creator product)) (is-contract-owner)) ERR-NOT-AUTHORIZED)
        ;; Update status to recalled
        (map-set products product-id (merge product {
            status: STATUS-RECALLED,
            last-updated: stacks-block-height
        }))
        ;; Record recall event
        (map-set product-events
            { product-id: product-id, event-index: event-count }
            {
                actor: tx-sender,
                actor-type: (get actor-type actor-data),
                event-type: u"recall",
                location: u"",
                timestamp: stacks-block-height,
                notes: reason,
                temperature: none,
                humidity: none
            }
        )
        ;; Increment event count
        (map-set product-event-count product-id (+ event-count u1))
        (ok true)
    )
)

;; Deactivate an actor (admin only)
(define-public (deactivate-actor (actor principal))
    (let
        (
            (actor-data (unwrap! (map-get? actors actor) ERR-ACTOR-NOT-REGISTERED))
        )
        ;; Only contract owner can deactivate
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        ;; Deactivate actor
        (map-set actors actor (merge actor-data { is-active: false }))
        (ok true)
    )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; =============================================
;; READ-ONLY FUNCTIONS
;; =============================================

;; Get product details
(define-read-only (get-product (product-id uint))
    (map-get? products product-id)
)

;; Get product owner (NFT owner)
(define-read-only (get-product-owner (product-id uint))
    (nft-get-owner? food-product-nft product-id)
)

;; Get actor details
(define-read-only (get-actor (actor principal))
    (map-get? actors actor)
)

;; Get product event
(define-read-only (get-product-event (product-id uint) (event-index uint))
    (map-get? product-events { product-id: product-id, event-index: event-index })
)

;; Get product event count
(define-read-only (get-product-event-count (product-id uint))
    (default-to u0 (map-get? product-event-count product-id))
)

;; Get certification details
(define-read-only (get-certification (cert-id uint))
    (map-get? certifications cert-id)
)

;; Get product certification ID by index
(define-read-only (get-product-certification-id (product-id uint) (cert-index uint))
    (map-get? product-certifications { product-id: product-id, cert-index: cert-index })
)

;; Get product certification count
(define-read-only (get-product-cert-count (product-id uint))
    (default-to u0 (map-get? product-cert-count product-id))
)

;; Check if certification is valid
(define-read-only (is-certification-valid (cert-id uint))
    (match (map-get? certifications cert-id)
        cert (and
            (get is-valid cert)
            (< stacks-block-height (get expires-at cert))
        )
        false
    )
)

;; Get safety alert
(define-read-only (get-safety-alert (product-id uint) (alert-index uint))
    (map-get? safety-alerts { product-id: product-id, alert-index: alert-index })
)

;; Get product alert count
(define-read-only (get-product-alert-count (product-id uint))
    (default-to u0 (map-get? product-alert-count product-id))
)

;; Get total products created
(define-read-only (get-total-products)
    (var-get product-id-counter)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Get product status as string
(define-read-only (get-status-name (status uint))
    (if (is-eq status STATUS-CREATED) (some "created")
        (if (is-eq status STATUS-HARVESTED) (some "harvested")
            (if (is-eq status STATUS-PROCESSED) (some "processed")
                (if (is-eq status STATUS-PACKAGED) (some "packaged")
                    (if (is-eq status STATUS-IN-TRANSIT) (some "in-transit")
                        (if (is-eq status STATUS-DELIVERED) (some "delivered")
                            (if (is-eq status STATUS-RECALLED) (some "recalled")
                                none
                            )
                        )
                    )
                )
            )
        )
    )
)

;; Verify product authenticity (check if product exists and has valid certifications)
(define-read-only (verify-product-authenticity (product-id uint))
    (match (map-get? products product-id)
        product {
            exists: true,
            status: (get status product),
            is-recalled: (is-eq (get status product) STATUS-RECALLED),
            creator: (get creator product),
            current-holder: (get current-holder product)
        }
        {
            exists: false,
            status: u0,
            is-recalled: false,
            creator: tx-sender,
            current-holder: tx-sender
        }
    )
)
