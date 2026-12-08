//
//  HouseholdInvitationListView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import SwiftUI

struct HouseholdInvitationListView: View {
    @State private var viewModel: HouseholdInvitationListViewModel
    @Environment(HouseholdRouter.self) private var router
    @Environment(\.container) private var container
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(viewModel: HouseholdInvitationListViewModel) {
        _viewModel = State(initialValue: viewModel)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading) {
                ForEach(viewModel.householdInvitations) { invitation in
                    HouseholdInvitationListItemView(
                        invitation: invitation,
                        isProcessing: viewModel.processingInvitationIDs.contains(invitation.id),
                        onAccept: { Task { await viewModel.accept(invitation) } },
                        onDecline: { Task { await viewModel.decline(invitation) } }
                    )
                    .transition(.identity)
                }
            }
            .animation(
                reduceMotion ? nil : .smooth(duration: 0.3),
                value: viewModel.householdInvitations.map(\.id)
            )
            .padding()
        }
        .frame(maxWidth: .infinity)
        .navigationTitle("household.invitations")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .overlay {
            if viewModel.householdInvitations.isEmpty {
                if viewModel.loadFailed && !viewModel.isLoading {
                    ContentUnavailableView {
                        Label("Unable to load invitations", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text("Check your connection and try again.")
                    } actions: {
                        Button("Try again") { Task { await viewModel.load() } }
                            .buttonStyle(.bordered)
                    }
                } else if viewModel.hasLoaded && !viewModel.isLoading {
                    ContentUnavailableView("No invitations", systemImage: "envelope.open",
                                           description: Text("When someone invites you to their household, the invitation shows up here."))
                } else {
                    ProgressView()
                }
            }
        }
        .task(id: viewModel.token) {
            await viewModel.load()
        }
        .refreshable {
            await viewModel.load(force: true)
        }
        .alert("Unable to load invitations", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}

#Preview {
    NavigationStack {
        HouseholdInvitationListView(viewModel: HouseholdInvitationListViewModel(
            store: .preview(), householdInvitationRepository: PreviewHouseholdInvitationRepository()
        ))
    }
    .environment(HouseholdRouter())
    .environment(AppState())
}
