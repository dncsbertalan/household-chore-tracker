import SwiftUI

/// Everything about a single chore: status, assignees, schedule, recent activity and the actions the user can take.
struct ChoreDetailView: View {
    @Environment(\.container) private var container
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @State private var viewModel: ChoreDetailViewModel
    @State private var isEditing = false
    @State private var isConfirmingDeletion = false
    @State private var rejectingCompletionId: UUID?
    @State private var isAssigning = false
    @State private var isShowingHistory = false
    /// Whether the header with the chore's name has scrolled out of view.
    @State private var isHeaderHidden = false
    private let requestedApproval: UUID?

    init(viewModel: ChoreDetailViewModel, requestedApproval: UUID? = nil) {
        _viewModel = State(initialValue: viewModel)
        self.requestedApproval = requestedApproval
    }

    var body: some View {
        Group {
            if let chore = viewModel.chore {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    let detail = ChoreDetailPresentation(chore: chore, now: context.date)
                    content(detail)
                }
            } else if viewModel.isLoading {
                ProgressView()
            } else {
                ContentUnavailableView {
                    Label("Chore unavailable", systemImage: "checklist")
                } description: {
                    Text(viewModel.errorMessage ?? "")
                } actions: {
                    Button("Refresh") { Task { await viewModel.load() } }
                }
            }
        }
        .background(Theme.Colors.groupedBackground)
        // Outside the TimelineView and the loaded branch, so the toolbar isn't rebuilt every minute or popped in.
        .toolbar { toolbar }
        .navigationTitle(viewModel.chore?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: viewModel.token) { await viewModel.load() }
        .refreshable { await viewModel.load(force: true) }
        .onChange(of: viewModel.mutationCount) { container.serverEvents.choresChanged(viewModel.choreId) }
        .sensoryFeedback(.success, trigger: viewModel.mutationCount)
        .animation(.easeInOut(duration: 0.2), value: viewModel.notice)
        .navigationDestination(isPresented: $isShowingHistory) {
            ChoreDetailHistoryView(household: viewModel.household, fetch: viewModel.history(page:))
        }
        .sheet(isPresented: $isAssigning) { ChoreAssigneePickerView(viewModel: viewModel) }
        .sheet(isPresented: $isEditing) { editSheet }
        .confirmationDialog("Delete this chore and its completion history?", isPresented: $isConfirmingDeletion) {
            Button("Delete chore", role: .destructive) { Task { await delete() } }
        }
        .confirmationDialog("Request changes?", isPresented: isRejecting, presenting: rejectingCompletionId) { id in
            Button("Request changes", role: .destructive) { Task { await viewModel.perform(.reject(id)) } }
        } message: { _ in
            Text("This reopens the chore for another completion attempt.")
        }
        .alert("Unable to update chore", isPresented: isShowingError) {
            Button("Refresh") { Task { await viewModel.load() } }
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: Sections

    private func content(_ detail: ChoreDetailPresentation) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxxl) {
                ChoreDetailHeader(detail: detail, householdName: viewModel.household?.name)
                if container.offlineSync.isPending(detail.chore.id) { SyncPendingBadge() }
                if let submission = detail.chore.pendingCompletion ?? detail.rejection {
                    ChoreReviewPanel(submission: submission, household: viewModel.household, chore: detail.chore)
                }
                ChoreFactsRow(detail: detail, lastCompletedAt: viewModel.recent.first?.submittedAt,
                              completionCount: viewModel.total)
                ChoreAssigneesSection(memberIds: assignedMemberIds(detail), household: viewModel.household,
                                      choreMembers: detail.chore.assignedMembers,
                                      canAssign: viewModel.canAssignMembers && appState.isOnline,
                                      onChangeAssignees: { isAssigning = true })
                if let description = detail.chore.description, !description.isEmpty {
                    TitledSection("Description") {
                        Text(description).textSelection(.enabled)
                    }
                }
                ChoreScheduleNotes(detail: detail)
                if !viewModel.recent.isEmpty {
                    ChoreRecentCompletionsSection(entries: viewModel.recent, member: member,
                                                  onShowAll: { isShowingHistory = true })
                }
                actions(detail)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.xxl)
        }
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 140 } action: { _, hidden in
            isHeaderHidden = hidden
        }
        .smoothScrollEdges()
    }

    private func actions(_ detail: ChoreDetailPresentation) -> some View {
        ChoreDetailActions(
            detail: detail,
            requestedApproval: requestedApproval,
            myMemberId: viewModel.household?.me.id,
            isOnline: appState.isOnline,
            isBusy: viewModel.isBusy,
            notice: viewModel.notice,
            onDismissNotice: viewModel.clearNotice,
            isRunning: isRunning,
            onAction: perform
        )
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        // The chore's name is in the header; it appears in the bar once the header scrolls away.
        ToolbarItem(placement: .principal) {
            Text(viewModel.chore?.title ?? "")
                .font(.headline)
                .lineLimit(1)
                .opacity(isHeaderHidden ? 1 : 0)
                .animation(.easeInOut(duration: 0.2), value: isHeaderHidden)
                .accessibilityHidden(!isHeaderHidden)
        }
        let permissions = viewModel.household?.me.householdRole.permissions ?? []
        let canEditOccurrence = viewModel.chore.map { ChoreDetailPresentation(chore: $0, now: .now).canEditOccurrence } ?? false
        let menu = ChoreDetailMenu(
            canEdit: permissions.contains(.choreUpdate) && canEditOccurrence,
            canAssign: viewModel.canAssignMembers,
            hasHistory: viewModel.total > 0,
            canDelete: permissions.contains(.choreDelete),
            onEdit: { isEditing = true },
            onAssign: { isAssigning = true },
            onShowHistory: { isShowingHistory = true },
            onDelete: { isConfirmingDeletion = true }
        )
        if menu.hasEntries {
            ToolbarItem(placement: .topBarTrailing) {
                // Editing, reassigning, deleting and the full history need the server.
                menu.disabled(viewModel.isBusy || !appState.isOnline)
            }
        }
    }

    @ViewBuilder private var editSheet: some View {
        if let chore = viewModel.chore, let household = viewModel.household {
            NavigationStack {
                CreateChoreView(viewModel: CreateChoreViewModel(household: household, repository: container.choreRepository,
                                                                editing: chore),
                                showsCancel: true)
            }
        }
    }

    // MARK: Helpers

    private var isRejecting: Binding<Bool> {
        Binding(get: { rejectingCompletionId != nil }, set: { if !$0 { rejectingCompletionId = nil } })
    }

    /// The assignee sheet shows its own errors, so the screen-level alert stays quiet while it is open.
    private var isShowingError: Binding<Bool> {
        Binding(get: { viewModel.chore != nil && viewModel.errorMessage != nil && !isAssigning },
                set: { if !$0 { viewModel.errorMessage = nil } })
    }

    /// Idle chores show the chore's default assignees; active ones show who the current occurrence belongs to.
    private func assignedMemberIds(_ detail: ChoreDetailPresentation) -> [UUID] {
        if detail.section == .idle { return detail.chore.assignedMemberIds }
        return detail.chore.occurrence?.assignedMemberIds ?? detail.chore.assignedMemberIds
    }

    private func member(_ id: UUID) -> HouseholdMemberResponse? {
        viewModel.household?.members.first { $0.id == id } ?? viewModel.chore?.assignedMembers.first { $0.id == id }
    }

    private func isRunning(_ action: ChoreDetailAction) -> Bool {
        if action == .start { return viewModel.isStarting }
        return viewModel.actionPath != nil && viewModel.actionPath == action.mutation?.path
    }

    private func perform(_ action: ChoreDetailAction) {
        if case .reject(let id) = action {
            rejectingCompletionId = id
        } else if let mutation = action.mutation {
            Task { await viewModel.perform(mutation) }
        } else {
            Task { await viewModel.startOccurrence() }
        }
    }

    private func delete() async {
        guard await viewModel.delete() else { return }
        dismiss()
        container.store.removeChore(viewModel.choreId)
        container.serverEvents.choresChanged()
    }
}
