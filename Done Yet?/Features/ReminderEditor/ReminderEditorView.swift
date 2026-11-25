import SwiftData
import SwiftUI

struct ReminderEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(NotificationService.self) private var notificationService
    @Environment(PurchaseService.self) private var purchaseService

    let mode: ReminderEditorMode
    let onSave: () -> Void

    @State private var viewModel: ReminderEditorViewModel
    @State private var errorMessage: String?
    @FocusState private var isTitleFocused: Bool
    /// Half height normally; shorter while typing, so the sheet doesn't climb to the top of the
    /// screen when the keyboard pushes it up.
    @State private var detent = PresentationDetent.medium
    private static let typingDetent = PresentationDetent.height(280)

    init(mode: ReminderEditorMode, onSave: @escaping () -> Void) {
        self.mode = mode
        self.onSave = onSave
        _viewModel = State(initialValue: ReminderEditorViewModel(mode: mode))
        // A new reminder opens with the keyboard up, so it starts at the typing height.
        if case .add = mode { _detent = State(initialValue: Self.typingDetent) }
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        NavigationStack {
            Form {
                Section {
                    TextField("", text: titleBinding)
                        .font(HandFont.body)
                        .foregroundStyle(AppColors.textPrimary)
                        .textInputAutocapitalization(.sentences)
                        .lineLimit(1)
                        .focused($isTitleFocused)
                        .accessibilityLabel("Title")
                        .accessibilityHint("You can include a day and time, like tomorrow at 4 pm")
                        // An example in place of the placeholder, with the parts that set the date and
                        // time highlighted, so people see they can type them right into the title.
                        .overlay(alignment: .leading) {
                            if viewModel.title.isEmpty {
                                ExampleTitlePlaceholder()
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                        }

                    if viewModel.title.isEmpty {
                        Text("Add a day or time and it's set for you.")
                            .font(HandFont.meta)
                            .foregroundStyle(AppColors.textSecondary)
                    }

                    if !viewModel.detectedSchedule.isEmpty {
                        DetectedScheduleChip(parts: viewModel.detectedSchedule) {
                            withAnimation(.snappy) { viewModel.dismissSmartTitle() }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    }

                    if viewModel.hasEnteredTitle, !viewModel.suggestions.isEmpty {
                        SuggestionChips(suggestions: viewModel.suggestions) { phrase in
                            withAnimation(.snappy) { viewModel.applySuggestion(phrase) }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    }
                }
                .listRowBackground(AppColors.cardBackground)

                if !viewModel.groups.isEmpty {
                    Section("List") {
                        Picker("List", selection: $viewModel.selectedGroupID) {
                            Text("No List").tag(UUID?.none)
                            ForEach(viewModel.groups) { group in
                                Label {
                                    Text(group.name)
                                } icon: {
                                    Circle().fill(Self.color(group.colorHex)).frame(width: 10, height: 10)
                                }
                                .tag(Optional(group.id))
                            }
                        }
                    }
                    .listRowBackground(AppColors.cardBackground)
                }

                if viewModel.hasEnteredTitle {
                    Section("Repeat") {
                        Picker("Repeat", selection: $viewModel.repeatType) {
                            ForEach(RepeatType.allCases) { type in
                                Text(type.displayName).tag(type)
                            }
                        }
                        if viewModel.repeatType == .custom {
                            Stepper(
                                "Every \(viewModel.repeatInterval) days",
                                value: $viewModel.repeatInterval,
                                in: 2...30
                            )

                            Text("Or select weekdays")
                                .font(HandFont.meta)
                                .foregroundStyle(.secondary)

                            WeekdaySelector(selectedWeekdays: $viewModel.selectedWeekdays) { weekday in
                                viewModel.toggleWeekday(weekday)
                            }
                        }
                    }
                    .listRowBackground(AppColors.cardBackground)

                    Section("When") {
                        Toggle("Date", isOn: Binding(
                            get: { viewModel.hasScheduledDate },
                            set: { viewModel.setHasScheduledDate($0) }
                        ))

                        if viewModel.hasScheduledDate {
                            DatePicker(
                                "Date",
                                selection: $viewModel.scheduledDate,
                                displayedComponents: .date
                            )
                        }

                        Toggle("Time", isOn: Binding(
                            get: { viewModel.hasScheduledTime },
                            set: { viewModel.setHasScheduledTime($0) }
                        ))

                        if viewModel.hasScheduledTime {
                            DatePicker(
                                "Time",
                                selection: $viewModel.scheduledTime,
                                displayedComponents: .hourAndMinute
                            )
                        }
                    }
                    .listRowBackground(AppColors.cardBackground)
                }
            }
            .scrollContentBackground(.hidden)
            .font(HandFont.body)
            .background(AppColors.pageBackground)
            .animation(.easeInOut(duration: 0.22), value: viewModel.hasEnteredTitle)
            .animation(.snappy, value: viewModel.detectedSchedule)
            .onAppear {
                if case .add = mode {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                        isTitleFocused = true
                    }
                }
            }
            .onChange(of: isTitleFocused) { _, focused in
                let newDetent: PresentationDetent = focused ? Self.typingDetent : .medium
                guard newDetent != detent else { return }
                withAnimation(.snappy) { detent = newDetent }
            }
            .navigationTitle(mode.navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelToolbarButton {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton(label: "Save") {
                        save()
                    }
                    .disabled(!viewModel.canSave)
                }
            }
            .alert("Something went wrong", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                if let errorMessage {
                    Text(errorMessage)
                }
            }
        }
        // Only one height is offered at a time: iOS jumps to the largest allowed height when the
        // keyboard appears, which is what made the sheet climb to the top.
        .presentationDetents([detent], selection: $detent)
    }

    private var titleBinding: Binding<String> {
        Binding(
            get: { viewModel.title },
            set: { newValue in
                let singleLine = newValue
                    .replacingOccurrences(of: "\n", with: " ")
                    .replacingOccurrences(of: "\r", with: " ")
                viewModel.title = String(singleLine.prefix(ReminderEditorViewModel.inputLimit))
                viewModel.titleDidChange()
            }
        )
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func save() {
        do {
            try viewModel.save()
            onSave()
            dismiss()
            // Ask for notification permission when it first becomes useful: a reminder with a time.
            if viewModel.hasScheduledTime, notificationService.authorizationStatus == .notDetermined {
                Task { await notificationService.requestPermission() }
            }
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

private struct WeekdaySelector: View {
    @Binding var selectedWeekdays: Set<Int>
    let onToggle: (Int) -> Void

    private let weekdays: [(Int, String)] = [
        (1, "S"), (2, "M"), (3, "T"), (4, "W"), (5, "T"), (6, "F"), (7, "S")
    ]

    var body: some View {
        HStack {
            ForEach(weekdays, id: \.0) { weekday, label in
                let isSelected = selectedWeekdays.contains(weekday)

                Button {
                    onToggle(weekday)
                } label: {
                    Text(label)
                        .font(HandFont.callout)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(isSelected ? AppColors.textPrimary : AppColors.hover, in: Circle())
                        .foregroundStyle(isSelected ? AppColors.pageBackground : AppColors.textPrimary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[weekday - 1])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

#Preview("Add") {
    ReminderEditorView(mode: .add) {}
        .modelContainer(AppSchema.modelContainer)
        .environment(NotificationService())
        .environment(PurchaseService())
}

/// What the title was understood to mean ("Tomorrow · 4:30 PM · Every day"), with a way to keep
/// the words as plain text instead.
private struct DetectedScheduleChip: View {
    let parts: [String]
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image("TabToday")
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .padding(.top, 3)
                .accessibilityHidden(true)
            Text(parts.joined(separator: " · "))
                .font(HandFont.callout)
                .lineLimit(2)
            Spacer(minLength: 0)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .frame(width: 44, height: 44, alignment: .top)
                    .padding(.top, 3)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Keep as text")
            .accessibilityHint("Saves the title word for word, without a schedule")
        }
        .foregroundStyle(AppColors.accentText)
        .padding(12)
        .background(AppColors.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

/// Quick picks under the title. Tapping one adds its words to the title, where it's read like typing.
private struct SuggestionChips: View {
    let suggestions: [String]
    let onPick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { phrase in
                    Button {
                        onPick(phrase)
                    } label: {
                        Text(phrase)
                            .font(HandFont.callout)
                            .foregroundStyle(AppColors.textPrimary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .overlay(Capsule().strokeBorder(AppColors.accent.opacity(0.5), lineWidth: 1))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Adds “\(phrase)” to the title")
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

/// "do grocery shopping tomorrow at 4 pm", with the day and time in the accent colour.
private struct ExampleTitlePlaceholder: View {
    var body: some View {
        Text(attributedText)
    }

    private var attributedText: AttributedString {
        var normal = AttributedString("do grocery shopping ")
        normal.swiftUI.foregroundColor = AppColors.textSecondary.opacity(0.7)
        var accent = AttributedString("tomorrow at 4 pm")
        accent.swiftUI.foregroundColor = AppColors.accentText.opacity(0.8)
        return normal + accent
    }
}
