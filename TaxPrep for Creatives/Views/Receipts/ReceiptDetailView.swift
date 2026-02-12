// ReceiptDetailView.swift
// TaxPrep for Creatives
//
// Shows the full details for a single Etsy receipt:
// buyer info, line items, financial breakdown, and estimated Etsy fees.

import SwiftUI

struct ReceiptDetailView: View {
    let receipt: Receipt

    private var summary: TaxYearSummary {
        TaxYearSummary(year: receipt.taxYear, receipts: [receipt])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Order header
                orderHeaderSection

                Divider()

                // Buyer & shipping address
                buyerSection

                Divider()

                // Line items
                transactionsSection

                Divider()

                // Financial summary
                financialSection

                // Refunds (if any)
                if !receipt.refunds.isEmpty {
                    Divider()
                    refundsSection
                }

                // Tax note
                taxNoteSection
            }
            .padding()
        }
        .navigationTitle("Order #\(receipt.receiptId, format: .number.grouping(.never))")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Sections

    private var orderHeaderSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Order #\(receipt.receiptId, format: .number.grouping(.never))")
                    .font(.headline)
                Text(receipt.createDate, style: .date)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusBadge(status: receipt.status)
        }
    }

    private var buyerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Buyer", systemImage: "person.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)

            Text(receipt.name)
                .font(.body)

            if receipt.isGift {
                Label("Gift order", systemImage: "gift.fill")
                    .font(.caption)
                    .foregroundStyle(.pink)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.firstLine)
                if let secondLine = receipt.secondLine, !secondLine.isEmpty {
                    Text(secondLine)
                }
                Text("\(receipt.city), \(receipt.state) \(receipt.zip)")
                Text(receipt.countryIso)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }

    private var transactionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Items Ordered", systemImage: "shippingbox.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)

            ForEach(receipt.transactions) { tx in
                TransactionRowView(transaction: tx)
            }
        }
    }

    private var financialSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Order Summary", systemImage: "dollarsign.circle.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)

            Group {
                FinancialRow(label: "Product subtotal", amount: receipt.subtotal.doubleValue)
                FinancialRow(label: "Shipping", amount: receipt.totalShippingCost.doubleValue)
                if receipt.totalTaxCost.amount > 0 {
                    FinancialRow(label: "Sales tax collected", amount: receipt.totalTaxCost.doubleValue, note: "pass-through")
                }
                if receipt.discountAmt.amount > 0 {
                    FinancialRow(label: "Discount", amount: -receipt.discountAmt.doubleValue)
                }
            }

            Divider()

            FinancialRow(label: "Grand total", amount: receipt.grandtotal.doubleValue, isBold: true)

            Divider()

            // Etsy fee estimate
            VStack(alignment: .leading, spacing: 4) {
                FinancialRow(
                    label: "Est. Etsy fees",
                    amount: summary.etsyFees,
                    note: "6.5% + 3% + $0.20/item",
                    isSubtraction: true
                )
                FinancialRow(
                    label: "Est. net income",
                    amount: summary.netIncome,
                    isBold: true
                )
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private var refundsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Refunds", systemImage: "arrow.uturn.backward.circle.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.orange)

            ForEach(Array(receipt.refunds.enumerated()), id: \.offset) { _, refund in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        if let reason = refund.reason {
                            Text(reason).font(.subheadline)
                        }
                        if let note = refund.noteFromSeller {
                            Text(note).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(Date(timeIntervalSince1970: TimeInterval(refund.createdTimestamp)), style: .date)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("-\(refund.amount.formatted)")
                        .foregroundStyle(.orange)
                        .fontWeight(.medium)
                }
            }
        }
    }

    private var taxNoteSection: some View {
        Text("Etsy fee estimates are for reference only. Actual fees may vary. Consult Etsy's payment statement for exact figures.")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .padding(.top, 8)
    }
}

// MARK: - Supporting Views

private struct StatusBadge: View {
    let status: ReceiptStatus

    var body: some View {
        Text(status.rawValue.capitalized)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(backgroundColor)
            .foregroundStyle(foregroundColor)
            .clipShape(Capsule())
    }

    private var backgroundColor: Color {
        switch status {
        case .completed: return .green.opacity(0.15)
        case .paid:      return .blue.opacity(0.15)
        case .open:      return .orange.opacity(0.15)
        case .canceled:  return .gray.opacity(0.15)
        }
    }

    private var foregroundColor: Color {
        switch status {
        case .completed: return .green
        case .paid:      return .blue
        case .open:      return .orange
        case .canceled:  return .gray
        }
    }
}

private struct TransactionRowView: View {
    let transaction: Transaction

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if transaction.isDigital {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.blue)
                        }
                        Text(transaction.title)
                            .font(.subheadline)
                            .lineLimit(2)
                    }
                    if !transaction.variations.isEmpty {
                        Text(transaction.variations.map { "\($0.formattedName): \($0.formattedValue)" }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(transaction.price.formatted)
                        .font(.subheadline.bold())
                    if transaction.quantity > 1 {
                        Text("Qty: \(transaction.quantity)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct FinancialRow: View {
    let label: String
    var amount: Double
    var note: String? = nil
    var isBold: Bool = false
    var isSubtraction: Bool = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(isBold ? .subheadline.bold() : .subheadline)
                if let note {
                    Text(note)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            Text(amount, format: .currency(code: "USD"))
                .font(isBold ? .subheadline.bold() : .subheadline)
                .foregroundStyle(isSubtraction ? .red : .primary)
        }
    }
}

// MARK: - Preview

#Preview {
    let sampleTransaction = Transaction(
        transactionId: 5001001,
        title: "Hand-Painted Watercolor Print - Forest Scene",
        description: "8x10 archival watercolor print",
        sellerUserId: 11111111,
        buyerUserId: 900001,
        createTimestamp: 1704326400,
        paidTimestamp: 1704412800,
        shippedTimestamp: 1704585600,
        quantity: 1,
        listingId: 8001001,
        receiptId: 3001001,
        price: Money(amount: 3500, divisor: 100, currencyCode: "USD"),
        shippingCost: Money(amount: 800, divisor: 100, currencyCode: "USD"),
        isDigital: false,
        listingImageId: nil,
        currency: "USD",
        variations: [TransactionVariation(formattedName: "Size", formattedValue: "8x10")]
    )

    let sampleReceipt = Receipt(
        receiptId: 3001001,
        shopId: 12345678,
        buyerUserId: 900001,
        buyerEmail: "sarah@example.com",
        name: "Sarah Johnson",
        firstLine: "123 Maple Street",
        secondLine: nil,
        city: "Portland",
        state: "OR",
        zip: "97201",
        formattedAddress: "123 Maple Street\nPortland, OR 97201",
        countryIso: "US",
        paymentMethod: "cc",
        sellerUserId: 11111111,
        createTimestamp: 1704326400,
        updateTimestamp: 1704412800,
        isGift: false,
        giftMessage: nil,
        grandtotal: Money(amount: 4725, divisor: 100, currencyCode: "USD"),
        subtotal: Money(amount: 3500, divisor: 100, currencyCode: "USD"),
        totalPrice: Money(amount: 4300, divisor: 100, currencyCode: "USD"),
        totalShippingCost: Money(amount: 800, divisor: 100, currencyCode: "USD"),
        totalTaxCost: Money(amount: 425, divisor: 100, currencyCode: "USD"),
        totalVatCost: Money.zero,
        discountAmt: Money.zero,
        giftWrapPrice: Money.zero,
        transactions: [sampleTransaction],
        refunds: [],
        status: .completed
    )

    NavigationStack {
        ReceiptDetailView(receipt: sampleReceipt)
    }
}
