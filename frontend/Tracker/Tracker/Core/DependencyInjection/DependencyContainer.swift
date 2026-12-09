//
//  DIContainer.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 15..
//

import Foundation

@MainActor
final class DependencyContainer {

    let householdRoleRepository: any HouseholdRoleRepositoryProtocol
    let choreSuggestionRepository: any ChoreSuggestionRepositoryProtocol
    let householdSuggestionRepository: any HouseholdSuggestionRepositoryProtocol
    let choreRepository: any ChoreRepositoryProtocol
    let notifications = InAppNotifications()
    let serverEvents: ServerEventCoordinator
    /// Shared copy of fetched households, chores and invitations.
    let store: DataStore
    /// Saved data and the outbox of changes made offline, for the signed-in user.
    let offlineSync: OfflineSync
    /// Completing, starting and creating chores while offline.
    let offlineChoreActions: OfflineChoreActions
    let avatarImages: AvatarImageCache
    let apiClient: APIClient
    let householdRepository: any HouseholdRepositoryProtocol
    let householdInvitationRepository: any HouseholdInvitationRepositoryProtocol
    let currentUserRepository: any CurrentUserRepositoryProtocol
    let tokenStore: any TokenStoreProtocol
    let authService: any AuthenticationServiceProtocol

    init(
        householdRoleRepository: (any HouseholdRoleRepositoryProtocol)? = nil,
        choreSuggestionRepository: (any ChoreSuggestionRepositoryProtocol)? = nil,
        householdSuggestionRepository: (any HouseholdSuggestionRepositoryProtocol)? = nil,
        choreRepository: (any ChoreRepositoryProtocol)? = nil,
        tokenStore: (any TokenStoreProtocol)? = nil,
        apiClient: APIClient? = nil,
        authService: (any AuthenticationServiceProtocol)? = nil,
        currentUserRepository: (any CurrentUserRepositoryProtocol)? = nil,
        householdRepository: (any HouseholdRepositoryProtocol)? = nil,
        householdInvitationRepository: (any HouseholdInvitationRepositoryProtocol)? = nil
    ) {
        let resolvedTokenStore = tokenStore ?? KeychainTokenStore()
        let resolvedAPIClient = apiClient
            ?? APIClient(tokenStore: resolvedTokenStore)

        self.choreSuggestionRepository = choreSuggestionRepository ?? ChoreSuggestionRepository(apiClient: resolvedAPIClient)
        self.householdSuggestionRepository = householdSuggestionRepository ?? HouseholdSuggestionRepository(apiClient: resolvedAPIClient)
        self.choreRepository = choreRepository ?? ChoreRepository(apiClient: resolvedAPIClient)
        self.householdRoleRepository = householdRoleRepository ?? HouseholdRoleRepository(apiClient: resolvedAPIClient)
        self.tokenStore = resolvedTokenStore
        let socket = WebSocketService(baseURL: resolvedAPIClient.baseURL, session: resolvedAPIClient.session,
                                      tokenRefresher: resolvedAPIClient.tokenRefresher)
        self.avatarImages = AvatarImageCache(client: resolvedAPIClient)
        self.apiClient = resolvedAPIClient

        self.authService = authService
            ?? AuthenticationService(
                apiClient: resolvedAPIClient,
                tokenStore: resolvedTokenStore
            )

        self.householdRepository = householdRepository
            ?? HouseholdRepository(apiClient: resolvedAPIClient)
        
        self.householdInvitationRepository = householdInvitationRepository
            ?? HouseholdInvitationRepository(apiClient: resolvedAPIClient)

        self.currentUserRepository = currentUserRepository
            ?? CurrentUserRepository(apiClient: resolvedAPIClient)
        self.store = DataStore(households: self.householdRepository, chores: self.choreRepository,
                               invitations: self.householdInvitationRepository, roles: self.householdRoleRepository)
        self.offlineSync = OfflineSync(store: store, sender: ChoreMutationSender(repository: self.choreRepository))
        self.offlineChoreActions = OfflineChoreActions(store: store, sync: offlineSync)
        self.serverEvents = ServerEventCoordinator(transport: socket, notifications: notifications,
                                                   chores: self.choreRepository, invitations: self.householdInvitationRepository,
                                                   store: self.store)
    }

    // MARK: - Mock

    static func mock() -> DependencyContainer {
        DependencyContainer(
            householdRoleRepository: PreviewHouseholdRoleRepository(),
            choreSuggestionRepository: PreviewChoreSuggestionRepository(),
            householdSuggestionRepository: PreviewHouseholdSuggestionRepository(),
            choreRepository: PreviewChoreRepository(),
            currentUserRepository: PreviewCurrentUserRepository(),
            householdRepository: PreviewHouseholdRepository(),
            householdInvitationRepository: PreviewHouseholdInvitationRepository()
        )
    }
}
