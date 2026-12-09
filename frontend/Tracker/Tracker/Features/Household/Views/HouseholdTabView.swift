//
//  HouseholdTabView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 16..
//

import SwiftUI

struct HouseholdTabView: View {
    @Environment(\.container) private var container
    @Environment(AppState.self) private var appState
    @State private var router = HouseholdRouter()
    
    var body: some View {
        NavigationStack(path: $router.path) {
            HouseholdListView(viewModel: HouseholdsViewModel(store: container.store))
                .navigationDestination(for: HouseholdRoute.self) { route in
                    destination(for: route)
                }
        }
        .sheet(item: $router.sheet) { sheet in
            sheetDestination(for: sheet)
        }
        .onChange(of: appState.notificationDestination, initial: true) {
            switch appState.notificationDestination {
            case .invitations: router.setRoot(.invitations)
            case .household(let id): router.setRoot(.householdDetail(id))
            case .households: router.popToRoot()
            case .chore, nil: return
            }
            router.dismissSheet()
            appState.notificationDestination = nil
        }
        .environment(router)
    }
    
    @ViewBuilder
    private func destination(for route: HouseholdRoute) -> some View {
        switch route {
        case .householdRoles(let householdId):
            HouseholdRolesView(viewModel: HouseholdRolesViewModel(householdId: householdId, store: container.store, repository: container.householdRoleRepository))
        case .householdSettings(let householdId):
            HouseholdSettingsView(viewModel: HouseholdSettingsViewModel(householdId: householdId, store: container.store,
                repository: container.householdRepository, invitationRepository: container.householdInvitationRepository))
        case .householdChores(let householdId):
            HouseholdChoreListView(viewModel: HouseholdDetailViewModel(householdId: householdId, store: container.store,
                choreRepository: container.choreRepository, offline: container.offlineChoreActions))
        case .choreDetail(let choreId):
            ChoreDetailView(viewModel: ChoreDetailViewModel(choreId: choreId, store: container.store, repository: container.choreRepository,
                                                            offline: container.offlineChoreActions))
        case .createChore(let household):
            CreateChoreView(viewModel: CreateChoreViewModel(household: household, repository: container.choreRepository,
                                                            offline: container.offlineChoreActions))
        case .invitations:
            HouseholdInvitationListView(viewModel: HouseholdInvitationListViewModel(store: container.store,
                householdInvitationRepository: container.householdInvitationRepository))
        case .householdDetail(let householdId):
            HouseholdDetailView(viewModel: HouseholdDetailViewModel(householdId: householdId, store: container.store,
                                                                    choreRepository: container.choreRepository,
                                                                    offline: container.offlineChoreActions))
        case .householdMemberDetails(let member, let isCurrentUser):
            HouseholdMemberDetailView(member: member, isCurrentUser: isCurrentUser, store: container.store,
                                      repository: container.householdRepository)
        }
    }
    
    @ViewBuilder
    private func sheetDestination(for sheet: HouseholdSheet) -> some View {
        NavigationStack {
            switch sheet {
            case .createChore(let household):
                CreateChoreView(viewModel: CreateChoreViewModel(household: household, repository: container.choreRepository,
                                                                offline: container.offlineChoreActions), showsCancel: true)
            case .assistedChore(let household):
                ChoreAssistanceView(viewModel: ChoreAssistanceViewModel(household: household, repository: container.choreSuggestionRepository),
                                    choreRepository: container.choreRepository)
            case .createHousehold:
                CreateHouseholdView(viewModel: CreateHouseholdViewModel(householdRepository: container.householdRepository))
            case .assistedHousehold:
                HouseholdAssistanceView(suggestionRepository: container.householdSuggestionRepository,
                                        householdRepository: container.householdRepository,
                                        choreRepository: container.choreRepository) { householdId in
                    router.navigate(to: .householdDetail(householdId))
                }
            case .createHouseholdInvitation(let household):
                CreateHouseholdInvitationView(viewModel: CreateHouseholdInvitationViewModel(
                    household: household, repository: container.householdInvitationRepository
                ))
            }
        }
    }
}

#Preview {
    HouseholdTabView()
        .environment(\.container, DependencyContainer.mock())
        .environment(AppState())
}
