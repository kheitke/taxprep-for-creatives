// PeopleListView.swift
// TaxPrep for Creatives
//
// Lists all people (owners & collaborators) with add, edit, and delete support.

import SwiftUI
import SwiftData

struct PeopleListView: View {
    @Query(sort: \Person.createdAt) private var people: [Person]
    @Query(sort: \EtsyShop.createdAt) private var shops: [EtsyShop]
    @Environment(\.modelContext) private var modelContext

    /// Person currently being edited; nil = show "new" form.
    @State private var editTarget: Person?
    @State private var isAddingNew = false

    var body: some View {
        Group {
            if people.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .navigationTitle("People")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { isAddingNew = true } label: {
                    Label("Add Person", systemImage: "person.badge.plus")
                }
            }
        }
        // New person sheet
        .sheet(isPresented: $isAddingNew) {
            PersonFormView(person: nil)
        }
        // Edit person sheet — uses .sheet(item:) so each person gets a fresh form
        .sheet(item: $editTarget) { person in
            PersonFormView(person: person)
        }
    }

    // MARK: - Subviews

    private var list: some View {
        List {
            ForEach(people) { person in
                PersonRowView(person: person, roleLabel: roleLabel(for: person), roleColor: roleColor(for: person))
                    .contentShape(Rectangle())
                    .onTapGesture { editTarget = person }
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
    }

    // MARK: - Role helpers

    private func roleLabel(for person: Person) -> String {
        let isOwner = shops.contains { $0.owner?.persistentModelID == person.persistentModelID }
        let isCollaborator = shops.contains { $0.collaborators.contains { $0.persistentModelID == person.persistentModelID } }
        switch (isOwner, isCollaborator) {
        case (true, true):  return "Owner & Collaborator"
        case (true, false): return "Owner"
        case (false, true): return "Collaborator"
        default:            return "No Role"
        }
    }

    private func roleColor(for person: Person) -> Color {
        let isOwner = shops.contains { $0.owner?.persistentModelID == person.persistentModelID }
        let isCollaborator = shops.contains { $0.collaborators.contains { $0.persistentModelID == person.persistentModelID } }
        switch (isOwner, isCollaborator) {
        case (true, true):  return .teal
        case (true, false): return .accentColor
        case (false, true): return .purple
        default:            return .secondary
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No People Yet", systemImage: "person.2.slash")
        } description: {
            Text("Add owners and collaborators to keep track of who's involved in the shop.")
        } actions: {
            Button("Add Person") { isAddingNew = true }
                .buttonStyle(.bordered)
        }
    }

    // MARK: - Delete

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(people[index])
        }
        try? modelContext.save()
    }
}

// MARK: - PersonRowView

private struct PersonRowView: View {
    let person: Person
    let roleLabel: String
    let roleColor: Color

    var body: some View {
        HStack(spacing: 14) {
            AvatarThumbnail(image: person.avatarImage)

            VStack(alignment: .leading, spacing: 3) {
                Text(person.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(roleLabel)
                    .font(.caption)
                    .foregroundStyle(roleColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(roleColor.opacity(0.12), in: Capsule())
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 6)
    }
}

// MARK: - AvatarThumbnail

/// 80pt avatar circle used in the list row.
private struct AvatarThumbnail: View {
    let image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: 80, height: 80)
        .clipShape(.circle)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        PeopleListView()
    }
    .modelContainer(for: [Person.self, EtsyShop.self], inMemory: true)
}
