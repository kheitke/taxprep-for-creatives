// TaxYearSummaryTests.swift
// TaxPrep for CreativesTests
//
// Tests for TaxYearSummary Schedule C calculations.
// TaxYearSummary is a pure value type — no SwiftData, no async, no UI.

import Testing
import Foundation
@testable import TaxPrep_for_Creatives

// MARK: - Test fixtures

/// Builds a minimal Receipt for testing without needing real Etsy data.
private func makeReceipt(
    receiptId: Int = 1,
    shopId: Int = 12345001,
    subtotalCents: Int = 0,
    shippingCents: Int = 0,
    taxCents: Int = 0,
    grandtotalCents: Int = 0,
    transactions: [Transaction] = [],
    refunds: [Refund] = [],
    year: Int = 2024,
    status: ReceiptStatus = .paid
) -> Receipt {
    // Jan 1 of the given year as a Unix timestamp
    var components = DateComponents()
    components.year = year; components.month = 1; components.day = 1
    let date = Calendar.current.date(from: components)!
    let timestamp = Int(date.timeIntervalSince1970)

    return Receipt(
        receiptId: receiptId,
        shopId: shopId,
        buyerUserId: 99,
        buyerEmail: "buyer@example.com",
        name: "Test Buyer",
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
        grandtotal: Money(amount: grandtotalCents, divisor: 100, currencyCode: "USD"),
        subtotal: Money(amount: subtotalCents, divisor: 100, currencyCode: "USD"),
        totalPrice: Money(amount: subtotalCents + shippingCents, divisor: 100, currencyCode: "USD"),
        totalShippingCost: Money(amount: shippingCents, divisor: 100, currencyCode: "USD"),
        totalTaxCost: Money(amount: taxCents, divisor: 100, currencyCode: "USD"),
        totalVatCost: .zero,
        discountAmt: .zero,
        giftWrapPrice: .zero,
        transactions: transactions,
        refunds: refunds,
        status: status
    )
}

/// Builds a minimal Transaction for testing.
private func makeTransaction(
    id: Int = 1,
    receiptId: Int = 1,
    priceCents: Int,
    quantity: Int = 1
) -> Transaction {
    Transaction(
        transactionId: id,
        title: "Test Item",
        description: "",
        sellerUserId: 1,
        buyerUserId: 99,
        createTimestamp: 1704067200, // 2024-01-01
        paidTimestamp: nil,
        shippedTimestamp: nil,
        quantity: quantity,
        listingId: 1,
        receiptId: receiptId,
        price: Money(amount: priceCents, divisor: 100, currencyCode: "USD"),
        shippingCost: .zero,
        isDigital: false,
        listingImageId: nil,
        currency: "USD",
        variations: []
    )
}

// MARK: - Tests

@Suite("TaxYearSummary")
struct TaxYearSummaryTests {

    // MARK: - Empty receipts

    @Test("empty receipts produce zero values")
    func emptyReceiptsProduceZeros() {
        let summary = TaxYearSummary(year: 2024, receipts: [])
        #expect(summary.productSubtotal == 0)
        #expect(summary.shippingIncome == 0)
        #expect(summary.salesTaxCollected == 0)
        #expect(summary.etsyFees == 0)
        #expect(summary.totalRefunds == 0)
        #expect(summary.netIncome == 0)
        #expect(summary.transactionCount == 0)
    }

    // MARK: - Product subtotal

    @Test("productSubtotal sums subtotals across receipts")
    func productSubtotalSumsCorrectly() {
        let receipts = [
            makeReceipt(receiptId: 1, subtotalCents: 3500),
            makeReceipt(receiptId: 2, subtotalCents: 1250)
        ]
        let summary = TaxYearSummary(year: 2024, receipts: receipts)
        #expect(summary.productSubtotal == 47.50)
    }

    // MARK: - Shipping income

    @Test("shippingIncome sums shipping across receipts")
    func shippingIncomeSumsCorrectly() {
        let receipts = [
            makeReceipt(receiptId: 1, shippingCents: 500),
            makeReceipt(receiptId: 2, shippingCents: 750)
        ]
        let summary = TaxYearSummary(year: 2024, receipts: receipts)
        #expect(summary.shippingIncome == 12.50)
    }

    // MARK: - Sales tax (pass-through)

    @Test("salesTaxCollected is not included in gross income")
    func salesTaxIsNotIncome() {
        let receipt = makeReceipt(subtotalCents: 2000, shippingCents: 300, taxCents: 180)
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        // Gross = product + shipping only
        #expect(summary.scheduleC_grossIncome == 23.00)
        // Tax is tracked separately
        #expect(summary.salesTaxCollected == 1.80)
    }

    // MARK: - Etsy fee calculation

    @Test("etsyFees calculated correctly for a single transaction")
    func etsyFeesForSingleTransaction() {
        // $20.00 item × 1 qty
        // listing fee:  $20.00 × 6.5% = $1.30
        // processing:   $20.00 × 3.0% = $0.60
        // flat fee:     $0.20
        // total:        $2.10
        let tx = makeTransaction(id: 1, receiptId: 1, priceCents: 2000, quantity: 1)
        let receipt = makeReceipt(receiptId: 1, transactions: [tx])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        #expect(abs(summary.etsyFees - 2.10) < 0.001)
    }

    @Test("etsyFees scales correctly with quantity")
    func etsyFeesScaleWithQuantity() {
        // $10.00 × 3 = $30.00 line total
        // listing:    $30.00 × 6.5% = $1.95
        // processing: $30.00 × 3.0% = $0.90
        // flat:       $0.20
        // total:      $3.05
        let tx = makeTransaction(id: 1, receiptId: 1, priceCents: 1000, quantity: 3)
        let receipt = makeReceipt(receiptId: 1, transactions: [tx])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        #expect(abs(summary.etsyFees - 3.05) < 0.001)
    }

    @Test("etsyFees accumulates across multiple transactions")
    func etsyFeesAccumulateAcrossTransactions() {
        let tx1 = makeTransaction(id: 1, receiptId: 1, priceCents: 1000) // $10 → $1.15
        let tx2 = makeTransaction(id: 2, receiptId: 1, priceCents: 2000) // $20 → $2.10
        let receipt = makeReceipt(receiptId: 1, transactions: [tx1, tx2])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        // tx1: $10 × 9.5% + $0.20 = $1.15
        // tx2: $20 × 9.5% + $0.20 = $2.10
        // total: $3.25
        #expect(abs(summary.etsyFees - 3.25) < 0.001)
    }

    // MARK: - Refunds

    @Test("totalRefunds sums refund amounts")
    func totalRefundsSumsCorrectly() {
        let refund = Refund(
            amount: Money(amount: 500, divisor: 100, currencyCode: "USD"),
            createdTimestamp: 1704067200,
            reason: "Item damaged",
            noteFromSeller: nil,
            userId: nil
        )
        let receipt = makeReceipt(receiptId: 1, refunds: [refund])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        #expect(summary.totalRefunds == 5.00)
    }

    @Test("refunds reduce netIncome")
    func refundsReduceNetIncome() {
        let tx = makeTransaction(id: 1, receiptId: 1, priceCents: 5000) // $50
        let refund = Refund(
            amount: Money(amount: 5000, divisor: 100, currencyCode: "USD"),
            createdTimestamp: 1704067200,
            reason: "Cancelled",
            noteFromSeller: nil,
            userId: nil
        )
        let receipt = makeReceipt(receiptId: 1, subtotalCents: 5000, transactions: [tx], refunds: [refund])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        // Full refund on a $50 item should give negative or zero net income
        #expect(summary.netIncome < 0)
    }

    // MARK: - Net income

    @Test("netIncome equals grossIncome minus fees minus refunds")
    func netIncomeFormula() {
        let tx = makeTransaction(id: 1, receiptId: 1, priceCents: 3000) // $30
        let receipt = makeReceipt(receiptId: 1, subtotalCents: 3000, shippingCents: 500, transactions: [tx])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt])
        let expected = summary.scheduleC_grossIncome - summary.etsyFees - summary.totalRefunds
        #expect(abs(summary.netIncome - expected) < 0.001)
    }

    // MARK: - Transaction count

    @Test("transactionCount totals transactions across all receipts")
    func transactionCountIsCorrect() {
        let receipt1 = makeReceipt(receiptId: 1, transactions: [
            makeTransaction(id: 1, receiptId: 1, priceCents: 1000),
            makeTransaction(id: 2, receiptId: 1, priceCents: 2000)
        ])
        let receipt2 = makeReceipt(receiptId: 2, transactions: [
            makeTransaction(id: 3, receiptId: 2, priceCents: 500)
        ])
        let summary = TaxYearSummary(year: 2024, receipts: [receipt1, receipt2])
        #expect(summary.transactionCount == 3)
    }
}
