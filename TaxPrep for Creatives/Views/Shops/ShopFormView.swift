// ShopFormView.swift
// TaxPrep for Creatives
//
// Sheet for adding a new shop manually.
// "Connect Etsy Account" is a placeholder — API integration is pending approval.

import SwiftUI
import SwiftData

struct ShopFormView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var shopName = ""
    @State private var title = ""
    @State private var welcomeMessage = ""
    @State private var shopUrl = ""
    @State private var showingConnectAlert = false

    private var canSave: Bool {
        !shopName.trimmingCharacters(in: .whitespaces).isEmpty &&
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Shop Identity") {
                    TextField("Shop handle (e.g. NicksNaks)", text: $shopName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Shop title (e.g. Nick's Naks)", text: $title)
                }

                Section("Details") {
                    TextField("Welcome message", text: $welcomeMessage, axis: .vertical)
                        .lineLimit(3...6)
                    TextField("Etsy shop URL", text: $shopUrl)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }

                Section {
                    Button {
                        showingConnectAlert = true
                    } label: {
                        Label("Connect Etsy Account", systemImage: "link.circle")
                    }
                } footer: {
                    Text("API integration coming soon. Enter your shop details manually in the meantime.")
                }
            }
            .navigationTitle("New Shop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!canSave)
                }
            }
            .alert("Coming Soon", isPresented: $showingConnectAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Etsy API integration is pending approval. You can add your shop details manually in the meantime.")
            }
        }
    }

    private func save() {
        // Use a timestamp-based ID for manually-created shops to avoid collision
        // with real Etsy shop IDs (which are typically much smaller integers).
        let newShop = EtsyShop(
            shopId: Int(Date().timeIntervalSince1970),
            shopName: shopName.trimmingCharacters(in: .whitespaces),
            title: title.trimmingCharacters(in: .whitespaces),
            welcomeMessage: welcomeMessage.trimmingCharacters(in: .whitespaces),
            shopUrl: shopUrl.trimmingCharacters(in: .whitespaces)
        )
        modelContext.insert(newShop)
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    ShopFormView()
        .modelContainer(for: EtsyShop.self, inMemory: true)
}
