import Foundation
import Observation

@Observable
@MainActor
final class ChoreListViewModel {
    private(set) var chores: [ChoreResponse] = []
    private(set) var households: [HouseholdSummaryResponse] = []

    struct HouseholdGroup: Identifiable {
        let id: UUID
        let name: String?
        let chores: [ChoreResponse]
    }

    var groups: [HouseholdGroup] {
        let names = Dictionary(households.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(grouping: chores, by: \.householdId).map { id, chores in
            HouseholdGroup(id: id, name: names[id], chores: chores)
        }.sorted {
            let order = ($0.name ?? "").localizedStandardCompare($1.name ?? "")
            return order == .orderedSame ? $0.id.uuidString < $1.id.uuidString : order == .orderedAscending
        }
    }

    private(set) var isLoading = false
    var errorMessage: String?
    @ObservationIgnored private let repository: any ChoreRepositoryProtocol

    @ObservationIgnored private let householdRepository: any HouseholdRepositoryProtocol

    init(repository: any ChoreRepositoryProtocol, householdRepository: any HouseholdRepositoryProtocol) {
        self.householdRepository = householdRepository
        self.repository = repository
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let choreResponse = repository.getAssignedToMe()
            async let householdResponse = householdRepository.getSummaries()
            let (response, summaries) = try await (choreResponse, householdResponse)
            try Task.checkCancellation()
            chores = response
            households = summaries
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }
}
