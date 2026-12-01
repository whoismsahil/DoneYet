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

                    // A row of quick-pick chips (list, repeat, date, time), each opening a small
                    // popover — Todoist's quick-add pattern — instead of a Form full of sections.
                    QuickOptionsRow(viewModel: viewModel)
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))

                    if viewModel.title.isEmpty {
                        Text("Add a day or time and it's set for you.")
                            .font(HandFont.meta)
                            .foregroundStyle(AppColors.textSecondary)
                    }

                    if !viewModel.detectedSchedule.isEmpty {
                        DetectedScheduleChip(parts: viewModel.detectedSchedule) {
                            withAnimation(.snappy) { viewModel.dismissSmartTitle() }
                        }
                        // Vertical only: the default side insets line the chip up with the dividers.
                        .listRowInsets(.vertical, 8)
                        // Otherwise the divider below starts at the chip's text, shorter than the rest.
                        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    }

                    if viewModel.hasEnteredTitle, !viewModel.suggestions.isEmpty {
                        SuggestionChips(suggestions: viewModel.suggestions) { phrase in
                            withAnimation(.snappy) { viewModel.applySuggestion(phrase) }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                    }
                }
                .listRowBackground(AppColors.cardBackground)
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

/// The list/repeat/date/time quick picks, each a small pill that opens a compact popover —
/// Todoist's quick-add row, in place of a Form full of sections.
private struct QuickOptionsRow: View {
    @Bindable var viewModel: ReminderEditorViewModel
    @State private var showingDate = false
    @State private var showingTime = false
    @State private var showingRepeat = false
    @State private var showingCustomRepeat = false

    private static let dateFormat = Date.FormatStyle.dateTime.month(.abbreviated).day()
    private static let timeFormat = Date.FormatStyle.dateTime.hour().minute()

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if !viewModel.groups.isEmpty {
                    listChip
                }
                repeatChip
                dateChip
                timeChip
            }
            .padding(.horizontal, 16)
        }
    }

    private var selectedGroup: ReminderGroup? {
        viewModel.groups.first { $0.id == viewModel.selectedGroupID }
    }

    private var listChip: some View {
        Menu {
            Button("No List") { viewModel.selectedGroupID = nil }
            ForEach(viewModel.groups) { group in
                Button(group.name) { viewModel.selectedGroupID = group.id }
            }
        } label: {
            if let group = selectedGroup {
                chip(icon: nil, dot: ReminderEditorView.color(group.colorHex), text: group.name, isSet: true)
            } else {
                chip(icon: "list.bullet", text: "List", isSet: false)
            }
        }
    }

    private var repeatChip: some View {
        Menu {
            ForEach(RepeatType.allCases.filter { $0 != .custom }) { type in
                Button(type.displayName) { viewModel.repeatType = type }
            }
            Button(viewModel.repeatType == .custom ? "Edit Custom…" : "Custom…") {
                showingCustomRepeat = true
            }
        } label: {
            chip(icon: "repeat", text: viewModel.repeatType == .never ? "Repeat" : repeatText, isSet: viewModel.repeatType != .never)
        }
        .sheet(isPresented: $showingCustomRepeat) {
            CustomRepeatSheet(viewModel: viewModel)
        }
    }

    private var repeatText: String {
        guard viewModel.repeatType == .custom else { return viewModel.repeatType.displayName }
        if !viewModel.selectedWeekdays.isEmpty {
            let symbols = Calendar.current.shortWeekdaySymbols
            let names = viewModel.selectedWeekdays.sorted().compactMap { $0 >= 1 && $0 <= 7 ? symbols[$0 - 1] : nil }
            return names.joined(separator: ", ")
        }
        return "Every \(viewModel.repeatInterval) days"
    }

    private var dateChip: some View {
        Button {
            if !viewModel.hasScheduledDate { viewModel.setHasScheduledDate(true) }
            showingDate = true
        } label: {
            chip(
                icon: "calendar",
                text: viewModel.hasScheduledDate ? viewModel.scheduledDate.formatted(Self.dateFormat) : "Date",
                isSet: viewModel.hasScheduledDate
            )
        }
        .popover(isPresented: $showingDate) {
            VStack(spacing: 12) {
                DatePicker("Date", selection: $viewModel.scheduledDate, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                if viewModel.hasScheduledDate {
                    Button("Remove Date", role: .destructive) {
                        viewModel.setHasScheduledDate(false)
                        showingDate = false
                    }
                }
            }
            .padding()
            .frame(minWidth: 320)
            .presentationCompactAdaptation(.popover)
        }
    }

    private var timeChip: some View {
        Button {
            if !viewModel.hasScheduledTime { viewModel.setHasScheduledTime(true) }
            showingTime = true
        } label: {
            chip(
                icon: "clock",
                text: viewModel.hasScheduledTime ? viewModel.scheduledTime.formatted(Self.timeFormat) : "Time",
                isSet: viewModel.hasScheduledTime
            )
        }
        .popover(isPresented: $showingTime) {
            VStack(spacing: 12) {
                DatePicker("Time", selection: $viewModel.scheduledTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                if viewModel.hasScheduledTime {
                    Button("Remove Time", role: .destructive) {
                        viewModel.setHasScheduledTime(false)
                        showingTime = false
                    }
                }
            }
            .padding()
            .presentationCompactAdaptation(.popover)
        }
    }

    private func chip(icon: String?, dot: Color? = nil, text: String, isSet: Bool) -> some View {
        HStack(spacing: 6) {
            // Every SF Symbol here (list.bullet, repeat, calendar, clock) has a different glyph
            // width, so without a fixed frame the gap before the text reads as uneven chip to
            // chip even though the HStack spacing is the same everywhere.
            Group {
                if let dot {
                    Circle().fill(dot).frame(width: 10, height: 10)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .medium))
                }
            }
            .frame(width: 14)
            Text(text)
                .font(HandFont.callout)
                .lineLimit(1)
        }
        .foregroundStyle(isSet ? AppColors.accentText : AppColors.textSecondary)
        .padding(.horizontal, 12)
        .frame(minHeight: 36)
        .background(isSet ? AppColors.accent.opacity(0.12) : AppColors.hover, in: Capsule())
        .contentShape(Capsule())
    }
}

/// The custom repeat's own small sheet: an interval stepper, or specific weekdays.
private struct CustomRepeatSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: ReminderEditorViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(
                        "Every \(viewModel.repeatInterval) days",
                        value: $viewModel.repeatInterval,
                        in: 2...30
                    )
                }
                .listRowBackground(AppColors.cardBackground)

                Section("Or select weekdays") {
                    WeekdaySelector(selectedWeekdays: $viewModel.selectedWeekdays) { weekday in
                        viewModel.toggleWeekday(weekday)
                    }
                }
                .listRowBackground(AppColors.cardBackground)
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.pageBackground)
            .onAppear { viewModel.repeatType = .custom }
            .navigationTitle("Custom Repeat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmToolbarButton { dismiss() }
                }
            }
        }
        .tint(AppColors.accent)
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
        HStack(alignment: .center, spacing: 8) {
            Image("TabToday")
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .accessibilityHidden(true)
            Text(parts.joined(separator: " · "))
                .font(HandFont.callout)
                .lineLimit(2)
            Spacer(minLength: 0)
            // Was a 44x44 tap target, which — inline in this HStack rather than overlaid — forced
            // the whole chip to that height even though the text is a single compact line.
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .frame(width: 24, height: 24)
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
