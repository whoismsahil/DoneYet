import SwiftUI

/// Manage lists (Apple Reminders calls these "Lists", Todoist "Projects"): create, rename,
/// recolor, reorder or delete them. Reminders in a deleted list stay, just un-assigned.
struct GroupListSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var groups: [ReminderGroup] = []
    @State private var errorMessage: String?
    @State private var editingGroup: ReminderGroup?
    @State private var showingNewGroup = false
    private let service = ReminderService()

    var body: some View {
        NavigationStack {
            Group {
                if groups.isEmpty {
                    WindEmptyState(message: "no lists yet.\nadd one with the + above")
                } else {
                    List {
                        ForEach(groups) { group in
                            Button {
                                editingGroup = group
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(Self.color(group.colorHex))
                                        .frame(width: 14, height: 14)
                                    Text(group.name)
                                        .font(HandFont.body)
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(AppColors.cardBackground)
                        }
                        .onDelete(perform: delete)
                        .onMove(perform: move)
                    }
                    // Rounded, margined rows — matching the card look the rest of the app uses
                    // (Settings) — instead of `.plain`'s edge-to-edge, unrounded rows.
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(AppColors.pageBackground)
            .navigationTitle("Lists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton { dismiss() }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingNewGroup = true
                    } label: {
                        Image("PlusStandalone")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 16, height: 16)
                            .foregroundStyle(AppColors.accent)
                    }
                    .accessibilityLabel("New list")
                }
            }
            .onAppear(perform: load)
            .sheet(item: $editingGroup) { group in
                GroupEditorSheet(group: group) { load() }
            }
            .sheet(isPresented: $showingNewGroup) {
                GroupEditorSheet(group: nil) { load() }
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .tint(AppColors.accent)
        .presentationDragIndicator(.visible)
    }

    private func load() {
        do {
            groups = try service.groups()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            do {
                try service.deleteGroup(groups[index])
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        load()
    }

    private func move(from source: IndexSet, to destination: Int) {
        groups.move(fromOffsets: source, toOffset: destination)
        do {
            try service.reorderGroups(groups.map(\.id))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    fileprivate static func color(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Create or edit a single list: its name and colour, with delete available once it exists.
private struct GroupEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let group: ReminderGroup?
    let onSave: () -> Void

    @State private var name: String
    @State private var colorHex: UInt32
    @State private var errorMessage: String?
    private let service = ReminderService()

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    init(group: ReminderGroup?, onSave: @escaping () -> Void) {
        self.group = group
        self.onSave = onSave
        _name = State(initialValue: group?.name ?? "")
        _colorHex = State(initialValue: group?.colorHex ?? GroupColor.choices[0])
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("List name", text: $name)
                        .font(HandFont.body)
                }
                .listRowBackground(AppColors.cardBackground)

                Section("Color") {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(GroupColor.choices, id: \.self) { hex in
                            swatch(hex)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .listRowBackground(AppColors.cardBackground)

                if group != nil {
                    Section {
                        Button("Delete List", role: .destructive, action: deleteGroup)
                    }
                    .listRowBackground(AppColors.cardBackground)
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.pageBackground)
            .navigationTitle(group == nil ? "New List" : "Edit List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelToolbarButton { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton(action: save)
                        .disabled(!canSave)
                }
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .tint(AppColors.accent)
        .presentationDragIndicator(.visible)
    }

    private func swatch(_ hex: UInt32) -> some View {
        let isSelected = colorHex == hex
        return Button {
            colorHex = hex
        } label: {
            Circle()
                .fill(GroupListSheet.color(hex))
                .frame(width: 32, height: 32)
                .overlay {
                    Circle()
                        .strokeBorder(AppColors.textPrimary, lineWidth: 2)
                        .padding(-4)
                        .opacity(isSelected ? 1 : 0)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if let group {
                try service.updateGroup(group, name: trimmed, colorHex: colorHex)
            } else {
                try service.createGroup(name: trimmed, colorHex: colorHex)
            }
            onSave()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteGroup() {
        guard let group else { return }
        do {
            try service.deleteGroup(group)
            onSave()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
