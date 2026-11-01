/*-------------------------------------------------------------------------------------------------------------------------
     File: Storekit_Purchases.swift
   Author: Kevin Messina
  Created: 10/28/26
 Modified: 10/28/2026 11:59 AM EDT
  Version: 4
   Source: CODEX: (GPT-5) 🤖AI Code a portion or all of this code.
 
©2026 Creative App Solutions, LLC. - All Rights Reserved.
--------------------------------------------------------------------------------------------------------------------------
NOTES:
Image values are asset names supplied by the consuming app. PrivateNotes are app-owned, in-memory metadata.
Subscription status is fetched on demand. No purchase actions or persistence are performed.
-------------------------------------------------------------------------------------------------------------------------*/

import Foundation
import StoreKit
import Observation

/// Catalog metadata for an in-app purchase; creating this value does not indicate ownership.
public struct StorekitPurchase {
    public enum ConsumableType: String, Identifiable {
        case Consumable = "Consumable"
        case NonConsumable = "Non-Consumable"
        
        public var id: String { rawValue }
    }

    public var referenceName: String
    public var productID: String
    public var type: ConsumableType
    public var appleID: String
    public var displayName: String
    public var description: String
    public var image: String
    public var price: Decimal
    public var displayPrice: String
    public var currency: Locale.Currency
    public var priceFormatStyle: Decimal.FormatStyle.Currency
    public var PrivateNotes: String

    public init(
        referenceName: String = "",
        productID: String = "",
        type: ConsumableType = .NonConsumable,
        appleID: String = "",
        displayName: String = "",
        description: String = "",
        image: String = "",
        price: Decimal = 0,
        displayPrice: String = "",
        currency: Locale.Currency = Locale.Currency("USD"),
        priceFormatStyle: Decimal.FormatStyle.Currency = .currency(code: "USD"),
        PrivateNotes: String = ""
    ) {
        self.referenceName = referenceName
        self.productID = productID
        self.type = type
        self.appleID = appleID
        self.displayName = displayName
        self.description = description
        self.image = image
        self.price = price
        self.displayPrice = displayPrice
        self.currency = currency
        self.priceFormatStyle = priceFormatStyle
        self.PrivateNotes = PrivateNotes
    }
}

/// Subscription catalog metadata with an optional snapshot of the subscriber's verified status.
public struct StorekitSubscription: Identifiable, Sendable {
    public let product: Product
    public var image: String
    public var PrivateNotes: String
    private let status: Product.SubscriptionInfo.Status?

    public var id: String { product.id }
    public var displayName: String { product.displayName }
    public var description: String { product.description }
    public var type: Product.ProductType { product.type }
    public var price: Decimal { product.price }
    public var displayPrice: String { product.displayPrice }
    public var currency: Locale.Currency { Locale.Currency(product.priceFormatStyle.currencyCode) }
    public var priceFormatStyle: Decimal.FormatStyle.Currency { product.priceFormatStyle }

    // Auto-renewable metadata is absent for non-renewing subscriptions.
    public var subscription: Product.SubscriptionInfo? { product.subscription }
    public var subscriptionGroupID: String? { subscription?.subscriptionGroupID }
    public var subscriptionPeriod: Product.SubscriptionPeriod? { subscription?.subscriptionPeriod }
    public var introductoryOffer: Product.SubscriptionOffer? { subscription?.introductoryOffer }
    public var promotionalOffers: [Product.SubscriptionOffer] { subscription?.promotionalOffers ?? [] }

    /// Both signed payloads must be verified and belong to this product before exposing account-specific values.
    private var verifiedRenewalInfo: Product.SubscriptionInfo.RenewalInfo? {
        guard let status,
              case .verified(let transaction) = status.transaction,
              transaction.productID == id,
              case .verified(let renewalInfo) = status.renewalInfo,
              renewalInfo.currentProductID == id else { return nil }
        return renewalInfo
    }

    public var renewalDate: Date? { verifiedRenewalInfo?.renewalDate }
    public var expirationDate: Date? {
        guard verifiedRenewalInfo != nil, let status,
              case .verified(let transaction) = status.transaction else { return nil }
        return transaction.expirationDate
    }
    public var renewalState: Product.SubscriptionInfo.RenewalState? {
        verifiedRenewalInfo == nil ? nil : status?.state
    }
    public var willAutoRenew: Bool? { verifiedRenewalInfo?.willAutoRenew }
    public var autoRenewPreference: String? { verifiedRenewalInfo?.autoRenewPreference }
    public var expirationReason: Product.SubscriptionInfo.RenewalInfo.ExpirationReason? {
        verifiedRenewalInfo?.expirationReason
    }

    /// Returns nil for products that are not subscriptions. Supply a fresh status snapshot when available.
    /// An introductory offer's presence does not establish the current customer's eligibility.
    public init?(product: Product, image: String = "", PrivateNotes: String = "", status: Product.SubscriptionInfo.Status? = nil) {
        guard product.type == .autoRenewable || product.type == .nonRenewable else { return nil }
        self.product = product
        self.image = image
        self.PrivateNotes = PrivateNotes
        self.status = product.type == .autoRenewable ? status : nil
    }
}


extension StorekitSubscription {
    /// Fetches group statuses, verifies both payloads, and selects only this product's status.
    /// Active access takes precedence; equally ranked records use the most recent purchase date and transaction ID.
    public func refreshedStatus() async throws -> Self {
        guard let subscription else {
            return Self(product: product, image: image, PrivateNotes: PrivateNotes)!
        }
        let statuses = try await subscription.status
        try Task.checkCancellation()
        var candidates: [(status: Product.SubscriptionInfo.Status, transaction: Transaction)] = []
        var verificationError: Error?

        for status in statuses {
            let transaction: Transaction
            switch status.transaction {
            case .verified(let value): transaction = value
            case .unverified(_, let error):
                verificationError = error
                continue
            }
            guard transaction.productID == id else { continue }
            switch status.renewalInfo {
            case .verified(let renewalInfo):
                guard renewalInfo.currentProductID == id else { continue }
                candidates.append((status, transaction))
            case .unverified(_, let error):
                verificationError = error
            }
        }

        let selected = candidates.max { lhs, rhs in
            let leftRank = Self.statusPriority(lhs.status.state)
            let rightRank = Self.statusPriority(rhs.status.state)
            if leftRank != rightRank { return leftRank < rightRank }
            if lhs.transaction.purchaseDate != rhs.transaction.purchaseDate {
                return lhs.transaction.purchaseDate < rhs.transaction.purchaseDate
            }
            return lhs.transaction.id < rhs.transaction.id
        }
        // A verification failure must not masquerade as a successful lookup with no subscription history.
        if selected == nil, let verificationError { throw verificationError }
        return Self(product: product, image: image, PrivateNotes: PrivateNotes, status: selected?.status)!
    }

    private static func statusPriority(_ state: Product.SubscriptionInfo.RenewalState) -> Int {
        switch state {
        case .subscribed: 5
        case .inGracePeriod: 4
        case .inBillingRetryPeriod: 3
        case .expired: 2
        case .revoked: 1
        default: 0
        }
    }
}

/// UI-observable, on-demand status lookup. A manager represents one selected product at a time.
@Observable @MainActor
public final class SubscriptionStatusManager {
    public struct LiveStatusInfo: Sendable {
        public let productID: String
        public let renewalDate: Date?
        public let expirationDate: Date?
        public let willAutoRenew: Bool
        public let autoRenewPreference: String?
        public let expirationReason: Product.SubscriptionInfo.RenewalInfo.ExpirationReason?
        public let renewalState: Product.SubscriptionInfo.RenewalState
    }

    public private(set) var statusInfo: LiveStatusInfo?
    public private(set) var isLoading = false
    public private(set) var error: Error?
    @ObservationIgnored private var requestID = UUID()

    public init() {}

    public func checkSubscriptionStatus(for product: Product) async {
        let currentRequest = UUID()
        requestID = currentRequest
        statusInfo = nil
        error = nil
        isLoading = false
        guard product.type == .autoRenewable, let subscription = StorekitSubscription(product: product) else { return }
        isLoading = true
        defer {
            if requestID == currentRequest { isLoading = false }
        }

        do {
            let result = try await subscription.refreshedStatus()
            try Task.checkCancellation()
            guard requestID == currentRequest,
                  let willAutoRenew = result.willAutoRenew,
                  let renewalState = result.renewalState else { return }
            statusInfo = LiveStatusInfo(
                productID: product.id,
                renewalDate: result.renewalDate,
                expirationDate: result.expirationDate,
                willAutoRenew: willAutoRenew,
                autoRenewPreference: result.autoRenewPreference,
                expirationReason: result.expirationReason,
                renewalState: renewalState
            )
        } catch {
            guard requestID == currentRequest, !Task.isCancelled else { return }
            self.error = error
        }
    }
}

@Observable @MainActor
public class StoreManager {
    // Array of Product IDs exactly as they appear in App Store Connect
    private let productIDs = [
        "bt_purchase_lifetime"
    ]
    
    public private(set) var storeProducts: [Product] = []
    public private(set) var isFetching = false

    public init() {}
    
    @MainActor
    public func fetchProductsFromAppStore() async {
        isFetching = true
        defer { isFetching = false }
        
        do {
            // Request metadata asynchronously directly from Apple's production servers
            let products = try await Product.products(for: productIDs)
            
            // Sort products by price ascending
            self.storeProducts = products.sorted(by: { $0.price < $1.price })
        } catch {
            print("Failed to fetch product metadata from App Store Connect: \(error.localizedDescription)")
        }
    }
}
