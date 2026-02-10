// SummaryCardView.swift
// TaxPrep for Creatives
//
// Reusable card for displaying a single Schedule C line item metric.

import SwiftUI

struct SummaryCardView: View {
    let title: String
    let subtitle: String
    let value: String
    var isSubtraction: Bool = false
    var isHighlighted: Bool = false
    var systemImage: String = "dollarsign"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: systemImage)
                    .font(.caption.bold())
                    .foregroundStyle(iconColor)
                Text(title)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(value)
                .font(.title2.bold())
                .foregroundStyle(amountColor)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(2)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isHighlighted ? Color.accentColor.opacity(0.08) : Color(.systemBackground))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isHighlighted ? Color.accentColor.opacity(0.3) : Color(.systemGray5),
                    lineWidth: 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var amountColor: Color {
        if isHighlighted { return .accentColor }
        if isSubtraction { return .red }
        return .primary
    }

    private var iconColor: Color {
        if isHighlighted { return .accentColor }
        if isSubtraction { return .red }
        return .secondary
    }
}

// MARK: - Preview

#Preview {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
        SummaryCardView(
            title: "Gross Income",
            subtitle: "Schedule C, Line 1",
            value: "$3,456.00",
            systemImage: "chart.line.uptrend.xyaxis"
        )
        SummaryCardView(
            title: "Etsy Fees",
            subtitle: "Schedule C, Line 10 (est.)",
            value: "$328.32",
            isSubtraction: true,
            systemImage: "percent"
        )
        SummaryCardView(
            title: "Net Income",
            subtitle: "Gross minus Etsy fees",
            value: "$3,127.68",
            isHighlighted: true,
            systemImage: "checkmark.seal.fill"
        )
        SummaryCardView(
            title: "Transactions",
            subtitle: "12 total",
            value: "12",
            systemImage: "shippingbox.fill"
        )
    }
    .padding()
}
