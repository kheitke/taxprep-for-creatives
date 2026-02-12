// PersonFormView.swift
// TaxPrep for Creatives
//
// Add / edit sheet for a Person profile.
// Avatar can be set via:
//   • PhotosPicker  (photo library / files)
//   • Paste from clipboard (long-press context menu)
//   • Drag-and-drop onto the avatar circle

import SwiftUI
import SwiftData
import PhotosUI

struct PersonFormView: View {
    // MARK: - Input

    /// Pass nil to create a new person; pass an existing Person to edit.
    let person: Person?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \EtsyShop.createdAt) private var shops: [EtsyShop]

    // MARK: - Form state

    @State private var name: String
    @State private var avatarImage: UIImage?

    @State private var pickerItem: PhotosPickerItem?
    @State private var isDropTargeted = false
    /// Holds the raw image waiting to enter the crop editor.
    @State private var pendingCropImage: UIImage?

    // MARK: - Init

    init(person: Person?) {
        self.person  = person
        _name        = State(initialValue: person?.name ?? "")
        _avatarImage = State(initialValue: person?.avatarImage)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                avatarSection
                detailsSection
                rolesSection
            }
            .navigationTitle(person == nil ? "New Person" : "Edit Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: pickerItem) { _, item in
                loadPickerImage(item)
            }
            // Crop sheet — presented whenever a raw image is ready to position
            .sheet(item: $pendingCropImage) { source in
                AvatarCropView(sourceImage: source) { cropped in
                    avatarImage = cropped
                }
            }
        }
    }

    // MARK: - Sections

    private var avatarSection: some View {
        Section {
            HStack {
                Spacer()
                AvatarWell(
                    image: $avatarImage,
                    isDropTargeted: $isDropTargeted,
                    pickerItem: $pickerItem,
                    pendingCropImage: $pendingCropImage
                )
                Spacer()
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 24, leading: 0, bottom: 24, trailing: 0))
        }
    }

    private var detailsSection: some View {
        Section("Profile") {
            TextField("Full name", text: $name)
                .textContentType(.name)
        }
    }

    /// Read-only section showing each shop where this person has a role.
    @ViewBuilder
    private var rolesSection: some View {
        // Only show for existing persons (new persons haven't been saved yet)
        if let person {
            Section {
                let roleEntries = shopRoles(for: person)
                if roleEntries.isEmpty {
                    Text("None")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(roleEntries, id: \.shopId) { entry in
                        LabeledContent(entry.shopTitle, value: entry.roleLabel)
                    }
                }
            } header: {
                Text("Roles")
            } footer: {
                Text("Roles are managed from each shop's Team section.")
            }
        }
    }

    private struct RoleEntry {
        let shopId: Int
        let shopTitle: String
        let roleLabel: String
    }

    private func shopRoles(for person: Person) -> [RoleEntry] {
        var entries: [RoleEntry] = []
        for shop in shops {
            let isOwner = shop.owner?.persistentModelID == person.persistentModelID
            let isCollaborator = shop.collaborators.contains { $0.persistentModelID == person.persistentModelID }
            if isOwner && isCollaborator {
                entries.append(RoleEntry(shopId: shop.shopId, shopTitle: shop.title, roleLabel: "Owner & Collaborator"))
            } else if isOwner {
                entries.append(RoleEntry(shopId: shop.shopId, shopTitle: shop.title, roleLabel: "Owner"))
            } else if isCollaborator {
                entries.append(RoleEntry(shopId: shop.shopId, shopTitle: shop.title, roleLabel: "Collaborator"))
            }
        }
        return entries
    }

    // MARK: - Helpers

    private func loadPickerImage(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                pendingCropImage = image
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let data = avatarImage?.avatarData()

        if let person {
            person.name       = trimmed
            person.avatarData = data
        } else {
            modelContext.insert(Person(name: trimmed, avatarData: data))
        }

        try? modelContext.save()
        dismiss()
    }
}

// MARK: - AvatarWell

/// The circular avatar picker that supports PhotosPicker, paste, and drop.
private struct AvatarWell: View {
    @Binding var image: UIImage?
    @Binding var isDropTargeted: Bool
    @Binding var pickerItem: PhotosPickerItem?
    @Binding var pendingCropImage: UIImage?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            avatarCircle
            editBadge
        }
        // Drag-and-drop: send raw image to crop editor
        .dropDestination(for: Data.self) { items, _ in
            guard let data = items.first, let img = UIImage(data: data) else { return false }
            pendingCropImage = img
            return true
        } isTargeted: { isDropTargeted = $0 }
        // Long-press → paste / remove
        .contextMenu { contextMenuItems }
        // PhotosPicker layered as invisible tap target so tapping the circle opens picker
        .overlay {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Color.clear.frame(width: 120, height: 120).clipShape(.circle)
            }
        }
    }

    private var avatarCircle: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: 120, height: 120)
        .clipShape(.circle)
        .overlay {
            // Drop-target highlight ring
            if isDropTargeted {
                Circle().strokeBorder(Color.accentColor, lineWidth: 3)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isDropTargeted)
    }

    private var editBadge: some View {
        Image(systemName: "pencil.circle.fill")
            .font(.title2)
            .foregroundStyle(.white, Color.accentColor)
            .shadow(radius: 2)
            .offset(x: 4, y: 4)
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        if let clipboardImage = UIPasteboard.general.image {
            Button {
                pendingCropImage = clipboardImage
            } label: {
                Label("Paste Image", systemImage: "doc.on.clipboard")
            }
        }
        if image != nil {
            Button(role: .destructive) {
                image = nil
            } label: {
                Label("Remove Photo", systemImage: "trash")
            }
        }
    }
}

// MARK: - Preview

#Preview("New Person") {
    PersonFormView(person: nil)
        .modelContainer(for: [Person.self, EtsyShop.self], inMemory: true)
}
