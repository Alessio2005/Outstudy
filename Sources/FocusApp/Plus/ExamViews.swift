import SwiftUI

// Tentamenmodus en doelen per vak (Outstudy Plus).
// Te vinden via Meer > Tentamens en doelen, en met een kaart op Vandaag zodra er een tentamen is.

/// "nog 12 dagen", "morgen", "vandaag".
func examCountdown(_ daysLeft: Int) -> String {
    switch daysLeft {
    case ..<0: return L("Voorbij", comment: "Tentamen in het verleden")
    case 0: return L("Vandaag", comment: "Tentamen is vandaag")
    case 1: return L("Morgen", comment: "Tentamen is morgen")
    default: return L("Nog \(daysLeft) dagen", comment: "Aftelling tot een tentamen")
    }
}

// MARK: - Overzicht

struct ExamsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plan: StudyPlanStore
    @EnvironmentObject private var plus: PlusStore
    @State private var editingExam: Exam?
    @State private var editingGoal: SubjectGoal?
    /// Na het kopen van Plus meteen verder met wat de gebruiker wilde toevoegen.
    @State private var pendingAdd: PendingAdd?

    private enum PendingAdd { case exam, goal }

    var body: some View {
        List {
            if !plus.isPlus {
                Section {
                    PlusLockedRow(title: L("Tentamenmodus hoort bij Plus"),
                                  message: L("Tentamens toevoegen is gratis. Met Plus kies je zelf je uren-doel, stel je doelen per vak in en zie je je plan op Vandaag. Wat je al hebt, blijft bewaard.")) {
                        plus.offer(.addExam)
                    }
                }
            }

            Section {
                let upcoming = ExamPlanner.upcoming(plan.exams)
                if upcoming.isEmpty {
                    Text("Nog geen tentamens gepland.").foregroundStyle(.secondary)
                }
                ForEach(upcoming) { exam in
                    Button { edit(exam) } label: {
                        ExamRow(exam: exam, plan: ExamPlanner.plan(for: exam, sessions: store.sessions))
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) { plan.delete(exam) } label: { Label("Verwijder", systemImage: "trash") }
                    }
                }
                Button { add(.exam) } label: { Label("Tentamen toevoegen", systemImage: "plus") }
                    .frame(minHeight: Theme.Size.minTapTarget)
            } header: {
                Text("Tentamens")
            } footer: {
                Text("Blokken met hetzelfde vak tellen mee vanaf de dag dat je het tentamen toevoegt. Outstudy verdeelt wat nog moet gelijk over de dagen tot het tentamen.")
            }

            Section {
                if plan.goals.isEmpty {
                    Text("Nog geen doelen per vak.").foregroundStyle(.secondary)
                }
                ForEach(plan.goals) { goal in
                    Button { if plus.isPlus { editingGoal = goal } else { plus.offer(.addExam) } } label: {
                        GoalRow(goal: goal, minutes: GoalProgress.minutesThisWeek(subject: goal.subject, sessions: store.sessions))
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) { plan.delete(goal) } label: { Label("Verwijder", systemImage: "trash") }
                    }
                }
                Button { add(.goal) } label: { Label("Doel per vak toevoegen", systemImage: "plus") }
                    .frame(minHeight: Theme.Size.minTapTarget)
            } header: {
                Text("Doelen per week")
            } footer: {
                Text("Een doel per vak helpt je tijd eerlijk te verdelen. De week begint op de eerste dag van de week in je regio.")
            }

            let past = ExamPlanner.past(plan.exams)
            if !past.isEmpty {
                Section("Voorbij") {
                    ForEach(past) { exam in
                        ExamRow(exam: exam, plan: ExamPlanner.plan(for: exam, sessions: store.sessions))
                            .swipeActions {
                                Button(role: .destructive) { plan.delete(exam) } label: { Label("Verwijder", systemImage: "trash") }
                            }
                    }
                }
            }
        }
        .navigationTitle(L("Tentamens en doelen"))
        .sheet(item: $editingExam) { exam in
            ExamEditor(exam: exam, isNew: !plan.exams.contains { $0.id == exam.id })
        }
        .sheet(item: $editingGoal) { goal in
            GoalEditor(goal: goal, isNew: !plan.goals.contains { $0.id == goal.id })
        }
        .onChange(of: plus.isPlus) { isPlus in
            guard isPlus, let pending = pendingAdd else { return }
            pendingAdd = nil
            // Even wachten tot de betaalmuur dicht is; twee sheets tegelijk kan niet.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { open(pending) }
        }
    }

    private func add(_ kind: PendingAdd) {
        // Een tentamen toevoegen is gratis; een doel per vak vraagt Plus.
        guard PlusAccess.allows(kind == .exam ? .examCountdown : .subjectGoals, hasPlus: plus.isPlus) else {
            pendingAdd = kind
            plus.offer(.addExam)
            return
        }
        open(kind)
    }

    private func open(_ kind: PendingAdd) {
        switch kind {
        case .exam:
            let inThreeWeeks = Calendar.current.date(byAdding: .day, value: 21, to: Date()) ?? Date()
            editingExam = Exam(subject: store.recentSubjects.first ?? "", date: inThreeWeeks, goalMinutes: 15 * 60)
        case .goal:
            editingGoal = SubjectGoal(subject: store.recentSubjects.first ?? "", weeklyMinutes: 3 * 60)
        }
    }

    private func edit(_ exam: Exam) {
        editingExam = exam
    }
}

// MARK: - Rijen

struct ExamRow: View {
    let exam: Exam
    let plan: ExamPlan

    private var status: String {
        if plan.isPast { return L("\(formatMinutes(plan.studiedMinutes)) gestudeerd", comment: "Tentamen voorbij") }
        if plan.goalReached { return L("Doel gehaald", comment: "Tentamen") }
        if plan.todayRemaining == 0 { return L("Vandaag klaar", comment: "Tentamen: dagdoel gehaald") }
        return L("Vandaag nog \(formatMinutes(plan.todayRemaining))", comment: "Tentamen: wat vandaag nog moet")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(exam.subject).font(.headline)
                Spacer(minLength: Theme.Spacing.s)
                Text(examCountdown(plan.daysLeft))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            ProgressView(value: plan.progress)
                .tint(Theme.Colors.accent)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline) {
                Text("\(formatMinutes(plan.studiedMinutes)) van \(formatMinutes(plan.goalMinutes))")
                    .monospacedDigit()
                Spacer(minLength: Theme.Spacing.s)
                if !plan.isPast && !plan.goalReached && !plan.onTrack {
                    Label("Achter op schema", systemImage: "exclamationmark.triangle")
                        .labelStyle(.titleAndIcon)
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            Text(status).font(.subheadline)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(plan.isPast ? "" : L("Tik om te wijzigen"))
    }
}

struct GoalRow: View {
    let goal: SubjectGoal
    let minutes: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(goal.subject).font(.headline)
                Spacer(minLength: Theme.Spacing.s)
                if minutes >= goal.weeklyMinutes {
                    Image(systemName: "checkmark.circle.fill").accessibilityLabel(L("Doel gehaald"))
                }
            }
            ProgressView(value: min(Double(minutes) / Double(max(goal.weeklyMinutes, 1)), 1))
                .tint(Theme.Colors.accent)
                .accessibilityHidden(true)
            Text("\(formatMinutes(minutes)) van \(formatMinutes(goal.weeklyMinutes)) deze week")
                .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
        }
        .padding(.vertical, Theme.Spacing.xs)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Rij met een slotje die uitlegt wat Plus hier doet. Tik = betaalmuur.
struct PlusLockedRow: View {
    let title: String
    let message: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                Image(systemName: "lock.fill").foregroundStyle(.tint).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(title).font(.headline)
                    Text(message).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Bekijk Plus").font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
                        .padding(.top, Theme.Spacing.xxs)
                }
            }
            .padding(.vertical, Theme.Spacing.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Bewerken

/// Vak kiezen uit eerdere blokken of zelf typen.
private struct SubjectField: View {
    @Binding var subject: String
    let suggestions: [String]

    var body: some View {
        TextField("Bijv. Statistiek", text: $subject)
            .limitText($subject, to: InputLimits.subject)
        if !suggestions.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(suggestions, id: \.self) { s in
                        Button(s) { subject = InputLimits.clamp(s, to: InputLimits.subject) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
            }
        }
    }
}

struct ExamEditor: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plan: StudyPlanStore
    @EnvironmentObject private var plus: PlusStore
    @Environment(\.dismiss) private var dismiss
    @State var exam: Exam
    let isNew: Bool

    private var hours: Binding<Int> {
        Binding(get: { exam.goalMinutes / 60 }, set: { exam.goalMinutes = $0 * 60 })
    }

    private var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Vak") {
                    SubjectField(subject: $exam.subject, suggestions: store.recentSubjects)
                }
                Section {
                    DatePicker("Datum", selection: $exam.date, in: (isNew ? tomorrow : .distantPast)..., displayedComponents: .date)
                    if PlusAccess.allows(.examGoalHours, hasPlus: plus.isPlus) {
                        Stepper(value: hours, in: 1...200) {
                            Text("Doel: \(hours.wrappedValue) uur studeren")
                        }
                    } else {
                        // Eigen uren-doel is Plus. Het standaarddoel blijft zichtbaar. Geen betaalmuur in dit
                        // scherm (twee sheets kunnen niet); de banner op het overzicht leidt naar Plus.
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            HStack {
                                Text("Doel: \(hours.wrappedValue) uur studeren")
                                Spacer(minLength: Theme.Spacing.s)
                                Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                            }
                            Text("Een eigen uren-doel kiezen hoort bij Plus.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Tentamen")
                } footer: {
                    Text("Tip: reken op 10 tot 20 uur voor een gewoon tentamen.")
                }
                if !isNew {
                    Section {
                        Button("Verwijder tentamen", role: .destructive) {
                            plan.delete(exam)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? L("Nieuw tentamen") : L("Tentamen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        plan.save(exam, hasPlus: plus.isPlus)
                        Haptics.success()
                        dismiss()
                    }
                    .confirmationTint()
                    .disabled(exam.subject.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct GoalEditor: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plan: StudyPlanStore
    @EnvironmentObject private var plus: PlusStore
    @Environment(\.dismiss) private var dismiss
    @State var goal: SubjectGoal
    let isNew: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("Vak") {
                    SubjectField(subject: $goal.subject, suggestions: store.recentSubjects)
                }
                Section {
                    Stepper(value: $goal.weeklyMinutes, in: 15...(40 * 60), step: 15) {
                        Text("\(formatMinutes(goal.weeklyMinutes)) per week")
                    }
                } header: {
                    Text("Doel")
                }
                if !isNew {
                    Section {
                        Button("Verwijder doel", role: .destructive) {
                            plan.delete(goal)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? L("Nieuw doel") : L("Doel"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bewaar") {
                        if plan.save(goal, hasPlus: plus.isPlus) == .requiresPlus {
                            // Plus liep af terwijl dit scherm open stond: niets bewaard, wel uitleg.
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { plus.offer(.addExam) }
                            return
                        }
                        Haptics.success()
                        dismiss()
                    }
                    .confirmationTint()
                    .disabled(goal.subject.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Kaart op Vandaag

/// Alleen voor Plus en alleen als er een komend tentamen is: aftelling, wat vandaag nog moet en
/// een knop die een blok start met het vak en de voorgestelde lengte al ingevuld.
struct ExamTodayCard: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var plan: StudyPlanStore
    @EnvironmentObject private var plus: PlusStore
    @State private var startExam: Exam?

    var body: some View {
        let upcoming = Array(ExamPlanner.upcoming(plan.exams).prefix(2))
        if PlusAccess.allows(.examTodayCard, hasPlus: plus.isPlus), !upcoming.isEmpty {
            Card {
                HStack(alignment: .firstTextBaseline) {
                    Text("Tentamens").font(Theme.Typography.sectionTitle).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Theme.Spacing.s)
                    NavigationLink { ExamsView() } label: {
                        Text("Alles").font(.subheadline)
                    }
                    .accessibilityLabel(L("Alle tentamens en doelen"))
                    .frame(minHeight: Theme.Size.minTapTarget)
                }
                    ForEach(Array(upcoming.enumerated()), id: \.element.id) { index, exam in
                        if index > 0 { Divider() }
                        let p = ExamPlanner.plan(for: exam, sessions: store.sessions)
                        HStack(alignment: .center, spacing: Theme.Spacing.m) {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                Text(exam.subject).font(.subheadline.weight(.semibold))
                                Text(examCountdown(p.daysLeft) + " · " + (p.todayRemaining > 0
                                    ? L("vandaag nog \(formatMinutes(p.todayRemaining))", comment: "Kaart Vandaag: tentamen")
                                    : L("vandaag klaar", comment: "Kaart Vandaag: tentamen")))
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: Theme.Spacing.s)
                            if p.todayRemaining > 0 {
                                Button { startExam = exam } label: {
                                    Label("Start", systemImage: "play.fill")
                                        .font(.subheadline.weight(.semibold))
                                }
                                .compactPrimaryButtonStyle()
                                .accessibilityLabel(L("Start blok voor \(exam.subject)"))
                            }
                        }
                    }
            }
            .sheet(item: $startExam) { exam in
                StartSessionView(subject: exam.subject,
                                 minutes: ExamPlanner.plan(for: exam, sessions: store.sessions).suggestedBlockMinutes)
            }
        }
    }
}
