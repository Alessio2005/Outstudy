import SwiftUI

/// Tab Plannen: de week vooruit zetten. Weekraster met vaste studietijden, tentamens met aftelling.
///
/// Agenda koppelen en een planvoorstel op basis van je beste tijdstip zijn Plus en komen later;
/// daar staan bewust nog geen knoppen voor (geen doodlopende acties).
struct PlanView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var screenTime: ScreenTimeManager
    @EnvironmentObject private var studyPlan: StudyPlanStore
    @State private var editingRule: FocusRule?
    @State private var editingExam: Exam?

    private var days: [Date] { WeekPlan.days() }
    private var schedules: [FocusRule] { screenTime.rules(of: .schedule) }
    private var weekNumber: Int { WeekPlan.calendar.component(.weekOfYear, from: Date()) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    WeekGrid(days: days, rules: schedules, exams: studyPlan.exams)
                        .padding(.vertical, Theme.Spacing.s)
                } header: {
                    Text("Week \(weekNumber)")
                } footer: {
                    let planned = WeekPlan.plannedMinutesPerWeek(rules: schedules)
                    if planned > 0 {
                        Text("\(formatMinutes(planned)) vaste studietijd per week.")
                    } else {
                        Text("Voeg een vaste studietijd toe, dan zie je hier je week.")
                    }
                }

                Section {
                    ForEach(studyPlan.upcomingExams) { exam in
                        Button { editingExam = exam } label: { PlanExamRow(exam: exam) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        let items = studyPlan.upcomingExams
                        for i in offsets { studyPlan.delete(items[i]) }
                    }
                    Button {
                        editingExam = Exam(subject: "", date: defaultExamDate)
                    } label: { Label("Tentamen toevoegen", systemImage: "plus") }
                } header: {
                    Text("Tentamens")
                } footer: {
                    Text("Tentamens blijven alleen op dit toestel.")
                }

                if !screenTime.isAuthorized {
                    Section { AuthorizationBanner() }
                }

                Section {
                    ForEach(schedules) { rule in
                        Button { editingRule = rule } label: { RuleRow(rule: rule) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        let items = schedules
                        for i in offsets { screenTime.delete(items[i]) }
                    }
                    Button {
                        editingRule = FocusRule(name: L("Studieblok"), kind: .schedule)
                    } label: { Label("Studietijd toevoegen", systemImage: "plus") }
                } header: {
                    Text("Vaste studietijden")
                } footer: {
                    Text("Start vanzelf op de gekozen dagen en tijden, ook als Outstudy dicht is. Een tijdvak duurt minstens 15 minuten.")
                }

                if let error = screenTime.lastError {
                    Section { Text(error).font(.footnote).foregroundStyle(Theme.Colors.critical) }
                }
            }
            .readableColumn()
            .navigationTitle(L("Plannen"))
            .profileToolbar()
            .sheet(item: $editingRule) { rule in
                RuleEditorView(rule: rule)
            }
            .sheet(item: $editingExam) { exam in
                PlanExamEditor(exam: exam)
            }
        }
    }

    /// Nieuw tentamen: over twee weken om 9:00.
    private var defaultExamDate: Date {
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: 14, to: cal.startOfDay(for: Date())) ?? Date()
        return cal.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
    }
}

// MARK: - Weekraster

/// Zeven kolommen (maandag t/m zondag) met de vaste studietijden als balkjes en een symbool op
/// tentamendagen. De hoogte van een balk volgt de duur. Betekenis hangt nooit alleen van kleur af:
/// elke kolom heeft een volledig VoiceOver-label.
struct WeekGrid: View {
    let days: [Date]
    let rules: [FocusRule]
    let exams: [Exam]
    var now = Date()

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.xs) {
            ForEach(days, id: \.self) { day in
                DayColumn(day: day,
                          blocks: WeekPlan.blocks(on: day, rules: rules),
                          exams: exams.filter { WeekPlan.calendar.isDate($0.date, inSameDayAs: day) },
                          now: now)
            }
        }
    }
}

private struct DayColumn: View {
    let day: Date
    let blocks: [PlannedBlock]
    let exams: [Exam]
    let now: Date

    @ScaledMetric(relativeTo: .subheadline) private var badge: CGFloat = 30
    @ScaledMetric(relativeTo: .caption) private var maxBar: CGFloat = 48

    private var cal: Calendar { WeekPlan.calendar }
    private var isToday: Bool { cal.isDate(day, inSameDayAs: now) }
    private var isPast: Bool { !isToday && day < now }
    private var weekday: Weekday { Weekday(rawValue: cal.component(.weekday, from: day)) ?? .monday }

    var body: some View {
        VStack(spacing: Theme.Spacing.xs) {
            Text(weekday.shortName)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: "\(cal.component(.day, from: day))")
                .font(.subheadline.weight(isToday ? .bold : .regular))
                .monospacedDigit()
                .foregroundStyle(isToday ? Theme.Colors.onAccent : (isPast ? Color.secondary : Color.primary))
                .frame(width: badge, height: badge)
                .background {
                    if isToday { Circle().fill(Theme.Colors.accent) }
                }
            VStack(spacing: 3) {
                ForEach(blocks) { block in
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isPast ? AnyShapeStyle(Color(uiColor: .secondaryLabel)) : AnyShapeStyle(.tint))
                        .frame(height: barHeight(block))
                }
            }
            .padding(.horizontal, 2)
            if !exams.isEmpty {
                Image(systemName: "graduationcap.fill")
                    .font(.caption)
                    .foregroundStyle(.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isToday ? .isSelected : [])
    }

    private func barHeight(_ block: PlannedBlock) -> CGFloat {
        min(max(CGFloat(block.minutes) / 60 * 16, 8), maxBar)
    }

    private var accessibilityText: String {
        var parts = [day.formatted(Date.FormatStyle().weekday(.wide).day().month(.wide).locale(AppLanguage.locale))]
        if isToday { parts.append(L("Vandaag")) }
        if blocks.isEmpty {
            parts.append(L("Geen vaste studietijd"))
        } else {
            for block in blocks {
                let time = "\(block.start.appFormatted(date: .omitted, time: .shortened)) – \(block.end.appFormatted(date: .omitted, time: .shortened))" // l10n-ok
                parts.append("\(block.name), \(time)") // l10n-ok
            }
        }
        for exam in exams { parts.append(L("Tentamen \(exam.subject)")) }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Tentamens

/// Regel met vak, datum en een aftelling in grote cijfers.
struct PlanExamRow: View {
    let exam: Exam
    var now = Date()

    private var days: Int { exam.daysUntil(from: now) }

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(exam.subject).font(.body.weight(.medium))
                Text(exam.date.appFormatted(date: .complete, time: .shortened))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            if days >= 2 {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(verbatim: "\(days)")
                        .font(Theme.Typography.metric)
                        .monospacedDigit()
                    Text("dagen")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text(exam.countdownText(from: now))
                    .font(.subheadline.weight(.semibold))
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        [exam.subject, exam.date.appFormatted(date: .complete, time: .shortened), exam.countdownText(from: now)]
            .joined(separator: ", ")
    }
}

/// Formulier voor een tentamen: vak en datum.
struct PlanExamEditor: View {
    @EnvironmentObject private var studyPlan: StudyPlanStore
    @EnvironmentObject private var plus: PlusStore
    @Environment(\.dismiss) private var dismiss
    @State private var exam: Exam
    @State private var confirmDelete = false
    private let isNew: Bool

    init(exam: Exam) {
        _exam = State(initialValue: exam)
        isNew = exam.subject.isEmpty
    }

    private var isValid: Bool { !exam.subject.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("Vak") {
                    TextField("Bijv. Statistiek", text: $exam.subject)
                        .limitText($exam.subject, to: InputLimits.subject)
                        .submitLabel(.done)
                }
                Section {
                    DatePicker("Datum", selection: $exam.date, in: Calendar.current.startOfDay(for: Date())...,
                               displayedComponents: [.date])
                    DatePicker("Tijd", selection: $exam.date, displayedComponents: [.hourAndMinute])
                } footer: {
                    Text(exam.countdownText())
                }
                if !isNew {
                    Section {
                        Button("Tentamen verwijderen", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? L("Nieuw tentamen") : L("Tentamen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        studyPlan.save(exam, hasPlus: plus.isPlus)
                        Haptics.selection()
                        dismiss()
                    }
                    .disabled(!isValid)
                    .confirmationTint()
                }
            }
            .confirmationDialog(L("Tentamen verwijderen?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Verwijder", role: .destructive) {
                    studyPlan.delete(exam)
                    dismiss()
                }
                Button("Annuleer", role: .cancel) {}
            }
        }
    }
}
