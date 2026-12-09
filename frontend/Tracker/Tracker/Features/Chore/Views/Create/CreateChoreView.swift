import SwiftUI

/// Form for creating a chore, or editing one when the view model was made with `editing:`.
struct CreateChoreView: View {
    @State private var viewModel: CreateChoreViewModel
    @Environment(\.container) private var container
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState

    private let showsCancel: Bool
    private let onCreated: (() -> Void)?

    init(viewModel: CreateChoreViewModel, showsCancel: Bool = false, onCreated: (() -> Void)? = nil) {
        self.showsCancel = showsCancel
        self.onCreated = onCreated
        _viewModel = State(initialValue: viewModel)
    }

    /// Offline, a form that needs the server turns read-only and keeps what was typed until the connection is back.
    private var isBlockedOffline: Bool { !appState.isOnline && !viewModel.worksOffline }

    var body: some View {
        Form {
            if isBlockedOffline {
                Section { OfflineFootnote() }
            }

            Section("Details") {
                TextField("Title", text: $viewModel.title)
                TextField("Description (optional)", text: $viewModel.description, axis: .vertical).lineLimit(3...6)
            }

            ChoreScheduleSection(viewModel: viewModel)
            ChoreAssignmentSection(household: viewModel.household, selection: $viewModel.assignedMemberIds,
                                   canAssign: viewModel.canAssign)
            if viewModel.maxApprovals > 0 || viewModel.requiredApprovalCount > 0 {
                ChoreApprovalSection(requiredApprovals: $viewModel.requiredApprovalCount, maxApprovals: viewModel.maxApprovals)
            }
        }
        .disabled(viewModel.isCreating || isBlockedOffline)
        .navigationTitle(viewModel.editing == nil ? Text("Create chore") : Text("Edit chore"))
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges()
        .interactiveDismissDisabled(viewModel.isCreating)
        .toolbar {
            if showsCancel {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                        .disabled(viewModel.isCreating)
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    Task {
                        await viewModel.create()
                        if viewModel.creationSucceeded {
                            container.serverEvents.choresChanged()
                            if let onCreated { onCreated() } else { dismiss() }
                        }
                    }
                }
                label: {
                    if viewModel.isCreating {
                        ProgressView()
                    } else {
                        Image(systemName: "checkmark")
                    }
                }
                .buttonStyle(.glassProminent)
                .disabled(!viewModel.canCreate || isBlockedOffline)
            }
        }
        .navigationBarBackButtonHidden(viewModel.isCreating)
        .alert("Unable to create chore", isPresented: Binding(
            get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) { viewModel.errorMessage = nil }
        } message: { Text(viewModel.errorMessage ?? "") }
    }
}

#Preview {
    NavigationStack {
        CreateChoreView(viewModel: CreateChoreViewModel(household: HouseholdResponse.mockData, repository: PreviewChoreRepository()))
    }
    .environment({ let state = AppState(); state.isOnline = true; return state }())
}
