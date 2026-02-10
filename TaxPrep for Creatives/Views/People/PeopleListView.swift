// PeopleListView.swift
// TaxPrep for Creatives
//
// Lists all people (owners & collaborators) with add, edit, and delete support.

import SwiftUI
import SwiftData

struct PeopleListView: View {
    @Query(sort: \Person.createdAt) private var people: [Person]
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
                PersonRowView(person: person)
                    .contentShape(Rectangle())
                    .onTapGesture { editTarget = person }
            }
            .onDelete(perform: delete)
        }
        .listStyle(.plain)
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

    var body: some View {
        HStack(spacing: 14) {
            AvatarThumbnail(image: person.avatarImage)

            VStack(alignment: .leading, spacing: 3) {
                Text(person.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(person.role.rawValue)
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

    private var roleColor: Color {
        switch person.role {
        case .owner:        return .accentColor
        case .collaborator: return .purple
        case .both:         return .teal
        }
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
    .modelContainer(for: Person.self, inMemory: true)
}
