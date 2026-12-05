import Foundation
import Observation

@Observable
@MainActor
final class ChoreAssistanceViewModel {
    var description = ""
    private(set) var suggestion: ChoreSuggestion?
    private(set) var isGenerating = false
    var errorMessage: String?
    let household: HouseholdResponse
    @ObservationIgnored private let repository: any ChoreSuggestionRepositoryProtocol
    @ObservationIgnored private var lastDescription: String?
    @ObservationIgnored private var key = UUID()
    init(household: HouseholdResponse, repository: any ChoreSuggestionRepositoryProtocol) {
        self.household = household; self.repository = repository
    }
    var canGenerate: Bool {
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return !isGenerating && !text.isEmpty && text.utf16.count <= 2000 && household.me.householdRole.permissions.contains(.choreCreate)
    }
    func generate() async {
        guard canGenerate else { return }
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if lastDescription != text { key = UUID(); lastDescription = text }
        isGenerating = true; errorMessage = nil; suggestion = nil
        defer { isGenerating = false }
        do {
            let draft = try await repository.suggest(householdId: household.id, description: text,
                timeZone: TimeZone.current.identifier, idempotencyKey: key)
            try Task.checkCancellation()
            suggestion = draft
        } catch is CancellationError {
        } catch { errorMessage = error.localizedDescription }
    }
}
