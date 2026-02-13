// FinancialAccount.swift
// TaxPrep for Creatives
//
// SwiftData model representing a bank account or expense card linked to a shop.
// Used to attribute income deposits and expenses to a specific person for
// per-person Schedule C calculations and 1099-NEC reporting.

import Foundation
import SwiftData

@Model
final class FinancialAccount {

    // MARK: - Identity

    /// Stable identifier. Used as a string key on EtsyShop and CachedListing.
    @Attribute(.unique) var accountUUID: UUID

    // MARK: - Account details

    /// Whether this is the shop's deposit (revenue) account or an expense card.
    var accountTypeRaw: String   // "deposit" | "expenseCard"

    /// Institution name (e.g. "Chase", "PayPal", "Wise").
    var institution: String

    /// Last 4 digits of the account/card number, if known.
    var last4: String?

    /// Optional user-facing nickname (e.g. "Nick's Business Checking").
    var nickname: String?

    // MARK: - Responsibility

    /// The Person responsible for this account.
    /// Stored as `personUUID.uuidString` to survive store migrations.
    var responsiblePersonUUID: String?

    // MARK: - Shop association

    /// The shop this account belongs to.
    var shopId: Int

    // MARK: - Metadata

    var createdAt: Date

    // MARK: - Init

    init(
        accountUUID: UUID = UUID(),
        accountType: AccountType,
        institution: String,
        last4: String? = nil,
        nickname: String? = nil,
        responsiblePersonUUID: String? = nil,
        shopId: Int
    ) {
        self.accountUUID = accountUUID
        self.accountTypeRaw = accountType.rawValue
        self.institution = institution
        self.last4 = last4
        self.nickname = nickname
        self.responsiblePersonUUID = responsiblePersonUUID
        self.shopId = shopId
        self.createdAt = Date()
    }

    // MARK: - Computed

    var accountType: AccountType {
        get { AccountType(rawValue: accountTypeRaw) ?? .deposit }
        set { accountTypeRaw = newValue.rawValue }
    }

    /// The display name shown in the UI.
    var displayName: String {
        if let nickname, !nickname.isEmpty {
            return nickname
        }
        var name = institution
        if let last4 {
            name += " •••• \(last4)"
        }
        return name
    }
}

// MARK: - AccountType

enum AccountType: String, CaseIterable, Codable {
    case deposit     = "deposit"
    case expenseCard = "expenseCard"

    var label: String {
        switch self {
        case .deposit:     return "Deposit Account"
        case .expenseCard: return "Expense Card"
        }
    }

    var systemImage: String {
        switch self {
        case .deposit:     return "building.columns"
        case .expenseCard: return "creditcard"
        }
    }
}
