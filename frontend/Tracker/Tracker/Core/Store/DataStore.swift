import Foundation

/// The app's shared, in-memory copy of fetched data, so screens show what is already known right away and the
/// same household or chore isn't downloaded by every screen. Server events and the app's own changes mark entries
/// stale (see `ServerEventCoordinator`); signing out clears everything.
@MainActor
final class DataStore {
    /// Key for caches that hold a single list.
    nonisolated enum All: Hashable, Sendable { case all }

    /// Full households, by household id.
    let households: DataCache<UUID, HouseholdResponse>
    /// The households list.
    let householdSummaries: DataCache<All, [HouseholdSummaryResponse]>
    /// Roles screen data (roles, household and what the user may do), by household id.
    let roles: DataCache<UUID, HouseholdRolesResponse>
    /// Every chore of a household, by household id.
    let householdChores: DataCache<UUID, [ChoreResponse]>
    /// The Chores tab: the user's chores across households.
    let choreOverview: DataCache<All, [ChoreResponse]>
    /// Chore detail screen data, by chore id.
    let choreSummaries: DataCache<UUID, ChoreSummaryResponse>
    /// Invitations the user received.
    let invitationInbox: DataCache<All, [HouseholdInvitationResponse]>
    /// Invitations a household sent, by household id.
    let sentInvitations: DataCache<UUID, [HouseholdInvitationResponse]>

    /// Whether the server can be reached; while it can't, the caches serve what they have without fetching.
    let connectivity: Connectivity

    init(households householdRepository: any HouseholdRepositoryProtocol,
         chores choreRepository: any ChoreRepositoryProtocol,
         invitations invitationRepository: any HouseholdInvitationRepositoryProtocol,
         roles roleRepository: any HouseholdRoleRepositoryProtocol,
         connectivity: Connectivity? = nil,
         now: @escaping () -> Date = Date.init) {
        self.connectivity = connectivity ?? Connectivity()
        households = DataCache(now: now, merge: { $1.version >= $0.version ? $1 : $0 }) {
            try await householdRepository.get(householdId: $0)
        }
        householdSummaries = DataCache(now: now) { _ in try await householdRepository.getSummaries() }
        roles = DataCache(now: now) { try await roleRepository.get(householdId: $0) }
        householdChores = DataCache(now: now, merge: Self.newestChores) { try await choreRepository.getAll(householdId: $0) }
        choreOverview = DataCache(now: now, merge: Self.newestChores) { _ in try await choreRepository.overview() }
        choreSummaries = DataCache(now: now, merge: { $1.chore.version >= $0.chore.version ? $1 : $0 }) {
            try await choreRepository.summary(choreId: $0)
        }
        invitationInbox = DataCache(now: now) { _ in try await invitationRepository.getAllCurrentlyActive() }
        sentInvitations = DataCache(now: now) { try await invitationRepository.getAll(householdId: $0) }

        let isReachable = { [connectivity = self.connectivity] in connectivity.isOnline }
        households.isReachable = isReachable
        householdSummaries.isReachable = isReachable
        roles.isReachable = isReachable
        householdChores.isReachable = isReachable
        choreOverview.isReachable = isReachable
        choreSummaries.isReachable = isReachable
        invitationInbox.isReachable = isReachable
        sentInvitations.isReachable = isReachable
    }

    // MARK: Writing changes

    /// Puts a chore the server just returned everywhere it is cached. An older copy never replaces a newer one.
    func apply(_ chore: ChoreResponse) {
        let replace: (inout [ChoreResponse]) -> Void = { list in
            if let index = list.firstIndex(where: { $0.id == chore.id }), chore.version >= list[index].version {
                list[index] = chore
            }
        }
        householdChores.update(chore.householdId, replace)
        choreOverview.update(.all, replace)
        choreSummaries.update(chore.id) { summary in
            if chore.version >= summary.chore.version {
                summary = ChoreSummaryResponse(chore: chore, recent: summary.recent, total: summary.total)
            }
        }
    }

    /// Adds a chore the lists don't have yet, such as one created offline. A chore already listed is updated instead.
    func insert(_ chore: ChoreResponse) {
        let add: (inout [ChoreResponse]) -> Void = { list in
            if let index = list.firstIndex(where: { $0.id == chore.id }) {
                list[index] = chore
            } else {
                list.append(chore)
            }
        }
        householdChores.update(chore.householdId, add)
        choreOverview.update(.all, add)
    }

    func removeChore(_ id: UUID) {
        householdChores.updateAll { $0.removeAll { $0.id == id } }
        choreOverview.update(.all) { $0.removeAll { $0.id == id } }
        choreSummaries.remove(id)
    }

    /// Keeps the household and roles caches in step after a roles change.
    func apply(_ roles: HouseholdRolesResponse) {
        self.roles.put(roles, for: roles.household.id)
        households.put(roles.household, for: roles.household.id)
    }

    /// Forgets a household the user left, deleted or lost access to.
    func removeHousehold(_ id: UUID) {
        households.remove(id)
        roles.remove(id)
        householdChores.remove(id)
        sentInvitations.remove(id)
        householdSummaries.update(.all) { $0.removeAll { $0.id == id } }
        choreOverview.update(.all) { $0.removeAll { $0.householdId == id } }
    }

    // MARK: Invalidation

    /// A chore changed, or any chore when `id` is nil. Its lists and its detail screen become stale.
    func choresChanged(_ id: UUID? = nil) {
        choreOverview.invalidateAll()
        householdChores.invalidateAll()
        if let id { choreSummaries.invalidate(id) } else { choreSummaries.invalidateAll() }
    }

    /// Households, members or roles changed. Chore permissions depend on roles, so chores go stale too.
    func householdsChanged() {
        households.invalidateAll()
        householdSummaries.invalidateAll()
        roles.invalidateAll()
        choresChanged()
    }

    func invitationsChanged() {
        invitationInbox.invalidateAll()
        sentInvitations.invalidateAll()
    }

    /// Forgets everything, for a sign-out or a different user.
    func clear() {
        households.clear()
        householdSummaries.clear()
        roles.clear()
        householdChores.clear()
        choreOverview.clear()
        choreSummaries.clear()
        invitationInbox.clear()
        sentInvitations.clear()
    }

    /// Keeps the newer copy of each chore when a list is fetched again.
    private static func newestChores(_ cached: [ChoreResponse], _ incoming: [ChoreResponse]) -> [ChoreResponse] {
        let known = Dictionary(cached.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return incoming.map { chore in
            if let existing = known[chore.id], existing.version > chore.version { return existing }
            return chore
        }
    }
}

extension DataStore {
    /// A store backed by the preview repositories, for previews and tests. Pass a repository to override one.
    static func preview(households: any HouseholdRepositoryProtocol = PreviewHouseholdRepository(),
                        chores: any ChoreRepositoryProtocol = PreviewChoreRepository(),
                        invitations: any HouseholdInvitationRepositoryProtocol = PreviewHouseholdInvitationRepository(),
                        roles: any HouseholdRoleRepositoryProtocol = PreviewHouseholdRoleRepository()) -> DataStore {
        DataStore(households: households, chores: chores, invitations: invitations, roles: roles)
    }
}
