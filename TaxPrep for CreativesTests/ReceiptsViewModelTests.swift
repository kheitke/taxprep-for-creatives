// ReceiptsViewModelTests.swift
// TaxPrep for CreativesTests
//
// Tests for ReceiptsViewModel filtering, year selection, and search.
// ReceiptsViewModel.update() takes plain arrays — no SwiftData needed.

import Testing
import Foundation
@testable import TaxPrep_for_Creatives

// MARK: - Fixture helpers

/// Creates a minimal CachedReceipt that round-trips through toReceipt().
private func makeCachedReceipt(
    receiptId: Int,
    shopId: Int = 12345001,
    year: Int = 2024,
    buyerName: String = "Test Buyer",
    status: ReceiptStatus = .paid
) throws -> CachedReceipt {
    // Build a Receipt, encode it, wrap in CachedReceipt
    let receipt = makeReceipt(
        receiptId: receiptId,
        shopId: shopId,
        buyerName: buyerName,
        year: year,
        status: status
    )
    let data = try JSONEncoder.etsyEncoder.encode(receipt)
    var components = DateComponents()
    components.year = year; components.month = 6; components.day = 1
    let date = Calendar.current.date(from: components)!
    return CachedReceipt(
        receiptId: receiptId,
        jsonData: data,
        year: year,
        createTimestamp: date,
        grandtotalCents: 0,
        buyerName: buyerName,
        statusRaw: status.rawValue,
        shopId: shopId
    )
}

/// Receipt factory shared with TaxYearSummaryTests.
private func makeReceipt(
    receiptId: Int,
    shopId: Int = 12345001,
    buyerName: String = "Test Buyer",
    year: Int = 2024,
    status: ReceiptStatus = .paid
) -> Receipt {
    var components = DateComponents()
    components.year = year; components.month = 6; components.day = 1
    let date = Calendar.current.date(from: components)!
    let timestamp = Int(date.timeIntervalSince1970)

    return Receipt(
        receiptId: receiptId,
        shopId: shopId,
        buyerUserId: 99,
        buyerEmail: "buyer@example.com",
        name: buyerName,
        firstLine: "1 Main St",
        secondLine: nil,
        city: "Testville",
        state: "CA",
        zip: "12345",
        formattedAddress: "1 Main St, Testville CA 12345",
        countryIso: "US",
        paymentMethod: "cc",
        sellerUserId: 1,
        createTimestamp: timestamp,
        updateTimestamp: timestamp,
        isGift: false,
        giftMessage: nil,
        grandtotal: .zero,
        subtotal: .zero,
        totalPrice: .zero,
        totalShippingCost: .zero,
        totalTaxCost: .zero,
        totalVatCost: .zero,
        discountAmt: .zero,
        giftWrapPrice: .zero,
        transactions: [],
        refunds: [],
        status: status
    )
}

// MARK: - Tests

@Suite("ReceiptsViewModel")
struct ReceiptsViewModelTests {

    // MARK: - Year filtering

    @Test("update filters receipts to selectedYear")
    func updateFiltersToSelectedYear() throws {
        let cached2024 = try makeCachedReceipt(receiptId: 1, year: 2024)
        let cached2025 = try makeCachedReceipt(receiptId: 2, year: 2025)

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [cached2024, cached2025], availableYears: [2025, 2024])

        #expect(vm.receipts.count == 1)
        #expect(vm.receipts.first?.receiptId == 1)
    }

    @Test("availableYears is set from the passed array")
    func availableYearsIsSet() throws {
        let vm = ReceiptsViewModel()
        vm.update(from: [], availableYears: [2025, 2024, 2023])
        #expect(vm.availableYears == [2025, 2024, 2023])
    }

    @Test("selectedYear snaps to most recent when out of range")
    func selectedYearSnapsToMostRecent() throws {
        let cached = try makeCachedReceipt(receiptId: 1, year: 2024)
        let vm = ReceiptsViewModel()
        vm.selectedYear = 1999 // not in availableYears
        vm.update(from: [cached], availableYears: [2025, 2024])
        #expect(vm.selectedYear == 2025)
    }

    @Test("selectedYear is preserved when still valid")
    func selectedYearPreservedWhenValid() throws {
        let cached = try makeCachedReceipt(receiptId: 1, year: 2024)
        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [cached], availableYears: [2025, 2024])
        #expect(vm.selectedYear == 2024)
    }

    // MARK: - Shop filtering

    @Test("update filters receipts to given shopId")
    func updateFiltersToShopId() throws {
        let shop1Receipt = try makeCachedReceipt(receiptId: 1, shopId: 12345001, year: 2024)
        let shop2Receipt = try makeCachedReceipt(receiptId: 2, shopId: 12345002, year: 2024)

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [shop1Receipt, shop2Receipt], availableYears: [2024], shopId: 12345001)

        #expect(vm.receipts.count == 1)
        #expect(vm.receipts.first?.shopId == 12345001)
    }

    @Test("update with nil shopId shows receipts from all shops")
    func nilShopIdShowsAllShops() throws {
        let shop1Receipt = try makeCachedReceipt(receiptId: 1, shopId: 12345001, year: 2024)
        let shop2Receipt = try makeCachedReceipt(receiptId: 2, shopId: 12345002, year: 2024)

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [shop1Receipt, shop2Receipt], availableYears: [2024], shopId: nil)

        #expect(vm.receipts.count == 2)
    }

    @Test("shop filter and year filter combine correctly")
    func shopAndYearFilterCombine() throws {
        let match    = try makeCachedReceipt(receiptId: 1, shopId: 12345001, year: 2024)
        let wrongShop = try makeCachedReceipt(receiptId: 2, shopId: 12345002, year: 2024)
        let wrongYear = try makeCachedReceipt(receiptId: 3, shopId: 12345001, year: 2025)

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [match, wrongShop, wrongYear], availableYears: [2025, 2024], shopId: 12345001)

        #expect(vm.receipts.count == 1)
        #expect(vm.receipts.first?.receiptId == 1)
    }

    // MARK: - Search

    @Test("filtered returns all receipts when searchText is empty")
    func emptySearchReturnsAll() throws {
        let r1 = try makeCachedReceipt(receiptId: 1, year: 2024, buyerName: "Alice Smith")
        let r2 = try makeCachedReceipt(receiptId: 2, year: 2024, buyerName: "Bob Jones")

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [r1, r2], availableYears: [2024])

        #expect(vm.filtered(by: "").count == 2)
    }

    @Test("filtered matches buyer name case-insensitively")
    func searchMatchesBuyerName() throws {
        let r1 = try makeCachedReceipt(receiptId: 1, year: 2024, buyerName: "Alice Smith")
        let r2 = try makeCachedReceipt(receiptId: 2, year: 2024, buyerName: "Bob Jones")

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [r1, r2], availableYears: [2024])

        let results = vm.filtered(by: "alice")
        #expect(results.count == 1)
        #expect(results.first?.name == "Alice Smith")
    }

    @Test("filtered matches receipt ID")
    func searchMatchesReceiptId() throws {
        let r1 = try makeCachedReceipt(receiptId: 12345, year: 2024, buyerName: "Alice")
        let r2 = try makeCachedReceipt(receiptId: 99999, year: 2024, buyerName: "Bob")

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [r1, r2], availableYears: [2024])

        let results = vm.filtered(by: "12345")
        #expect(results.count == 1)
        #expect(results.first?.receiptId == 12345)
    }

    @Test("filtered returns empty when no match")
    func searchReturnsEmptyForNoMatch() throws {
        let r1 = try makeCachedReceipt(receiptId: 1, year: 2024, buyerName: "Alice")

        let vm = ReceiptsViewModel()
        vm.selectedYear = 2024
        vm.update(from: [r1], availableYears: [2024])

        #expect(vm.filtered(by: "zzznomatch").isEmpty)
    }

    // MARK: - Empty state

    @Test("empty cached array produces empty receipts")
    func emptyCachedProducesEmptyReceipts() {
        let vm = ReceiptsViewModel()
        vm.update(from: [], availableYears: [])
        #expect(vm.receipts.isEmpty)
    }
}
