import Foundation

/// Opslag van tentamens en doelen per vak (exams.json in de gewone gegevensmap van de app).
/// Staat los van `AppStore`, maar in dezelfde map: wissen en back-ups gaan dus vanzelf mee.
///
/// Verloopt Plus, dan blijft alles bewaard en zichtbaar in de export; alleen bewerken en de kaart
/// op Vandaag vragen Plus.
@MainActor
final class StudyPlanStore: ObservableObject {
    static let fileName = "exams.json" // l10n-ok

    enum SaveOutcome: Equatable { case saved, requiresPlus, invalid }

    @Published private(set) var data: StudyPlanData
    @Published var lastError: String?
    private let url: URL

    init(folder: URL = LocalFiles.dataFolder) {
        url = folder.appendingPathComponent(Self.fileName)
        data = Self.load(from: url)
    }

    static func load(from url: URL) -> StudyPlanData {
        guard let raw = try? Data(contentsOf: url) else { return StudyPlanData() }
        return (try? JSONDecoder().decode(StudyPlanData.self, from: raw)) ?? StudyPlanData()
    }

    /// Opnieuw inlezen, bijvoorbeeld na "Alle gegevens wissen".
    func reload() { data = Self.load(from: url) }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try LocalFiles.write(try JSONEncoder().encode(data), to: url)
        } catch {
            lastError = L("Opslaan is mislukt (\(Self.fileName)): \(error.localizedDescription)")
        }
    }

    var exams: [Exam] { data.exams }

    /// Tentamens die nog komen (vandaag meegeteld), het eerstvolgende eerst.
    var upcomingExams: [Exam] {
        data.exams.filter { $0.isUpcoming() }.sorted { $0.date < $1.date }
    }
    var goals: [SubjectGoal] { data.goals }

    // MARK: Tentamens

    /// Bewaart een tentamen. Zonder Plus kan wel vak en datum, maar niet het uren-doel: een nieuw
    /// tentamen krijgt dan het standaarddoel en een bestaand tentamen houdt zijn doel.
    @discardableResult
    func save(_ exam: Exam, hasPlus: Bool) -> SaveOutcome {
        var exam = exam
        exam.subject = InputLimits.clean(exam.subject, to: InputLimits.subject)
        guard !exam.subject.isEmpty else { return .invalid }
        if PlusAccess.allows(.examGoalHours, hasPlus: hasPlus) {
            exam.goalMinutes = min(max(exam.goalMinutes, 60), 200 * 60)
        } else {
            exam.goalMinutes = data.exams.first { $0.id == exam.id }?.goalMinutes ?? Exam.defaultGoalMinutes
        }
        if let i = data.exams.firstIndex(where: { $0.id == exam.id }) { data.exams[i] = exam } else { data.exams.append(exam) }
        save()
        return .saved
    }

    func delete(_ exam: Exam) {
        data.exams.removeAll { $0.id == exam.id }
        save()
    }

    // MARK: Doelen per vak

    /// Bewaart een doel per vak. Toevoegen en wijzigen vraagt Plus; zonder Plus verandert er niets.
    @discardableResult
    func save(_ goal: SubjectGoal, hasPlus: Bool) -> SaveOutcome {
        guard PlusAccess.allows(.subjectGoals, hasPlus: hasPlus) else { return .requiresPlus }
        var goal = goal
        goal.subject = InputLimits.clean(goal.subject, to: InputLimits.subject)
        goal.weeklyMinutes = min(max(goal.weeklyMinutes, 15), 40 * 60)
        guard !goal.subject.isEmpty else { return .invalid }
        // Eén doel per vak: een nieuw doel voor een bestaand vak vervangt het oude.
        data.goals.removeAll { $0.id != goal.id && SubjectKey.matches($0.subject, goal.subject) }
        if let i = data.goals.firstIndex(where: { $0.id == goal.id }) { data.goals[i] = goal } else { data.goals.append(goal) }
        save()
        return .saved
    }

    func delete(_ goal: SubjectGoal) {
        data.goals.removeAll { $0.id == goal.id }
        save()
    }

    func goal(for subject: String) -> SubjectGoal? {
        data.goals.first { SubjectKey.matches($0.subject, subject) }
    }

    #if DEBUG
    /// Voorbeeldtentamens voor screenshots (alleen Debug, wordt nooit opgeslagen).
    func loadScreenshotDemo() {
        let cal = Calendar.current
        let start = cal.date(byAdding: .day, value: -6, to: Date()) ?? Date()
        data = StudyPlanData(
            exams: [
                Exam(subject: L("Statistiek", comment: "Voorbeeldvak voor screenshots"),
                     date: cal.date(byAdding: .day, value: 12, to: Date()) ?? Date(), goalMinutes: 15 * 60, countFrom: start),
                Exam(subject: L("Onderzoek", comment: "Voorbeeldvak voor screenshots"),
                     date: cal.date(byAdding: .day, value: 19, to: Date()) ?? Date(), goalMinutes: 10 * 60, countFrom: start),
            ],
            goals: [SubjectGoal(subject: L("Design Challenge", comment: "Voorbeeldvak voor screenshots"), weeklyMinutes: 4 * 60)])
    }
    #endif
}
