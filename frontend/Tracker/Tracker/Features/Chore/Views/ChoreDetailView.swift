import SwiftUI

struct ChoreDetailView: View {
    @Environment(\.container) private var container
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDeletion = false
    @State private var showsAssignments = false
    @State private var viewModel: ChoreDetailViewModel
    @Environment(AppState.self) private var appState

    private let requestedApproval: UUID?

    init(viewModel: ChoreDetailViewModel, requestedApproval: UUID? = nil) {
        _viewModel = State(initialValue: viewModel)
        self.requestedApproval = requestedApproval
    }

    var body: some View {
        List {
            if let chore = viewModel.chore {
                if let description = chore.description, !description.isEmpty {
                    Section {
                        Text(description)
                    }
                }
                
                if chore.isOnDemand {
                    Section {
                        Label("On demand", systemImage: "hand.tap")
                        if chore.actions?.canCreateOccurrence == true {
                            Button {
                                Task { await viewModel.startOccurrence() }
                            } label: {
                                HStack {
                                    Text("Start occurrence")
                                    if viewModel.isStarting { ProgressView() }
                                }
                            }
                            .disabled(viewModel.isBusy)
                        }
                    } footer: {
                        Text("This is a reusable chore. Start an occurrence when it needs to be done.")
                    }
                }
                
                if let schedule = chore.schedule, !chore.isOnDemand {
                    Section("Schedule") {
                        Label(schedule.summary, systemImage: "repeat")
                        if schedule.scheduleType == "AFTER_COMPLETION", chore.requiredApprovalCount > 0 {
                            Text("The next interval starts when the final approval arrives.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Current occurrence") {
                    if chore.section(at: .now) == .idle { Text("Ready to start") }
                    else if let occurrence = chore.occurrence {
                        occurrenceDetails(occurrence)
                    } else {
                        Text("No occurrence started yet.").foregroundStyle(.secondary)
                    }
                }
                
                if let submission = chore.pendingCompletion {
                    Section("Awaiting approval") {
                        completionInfo(submission)
                        let count = submission.approvals?.count ?? 0
                        let required = submission.requiredApprovalCount ?? chore.requiredApprovalCount
                        ProgressView(value: Double(count), total: Double(max(1, required))) {
                            Text("\(count) of \(required) approvals")
                        }.tint(.orange)
                        if submission.approvals?.contains(where: { $0.reviewedByHouseholdMemberId == viewModel.household?.me.id }) == true {
                            Label("You approved this completion", systemImage: "checkmark.circle")
                        }
                    }
                }
                if chore.actions?.canComplete == true || chore.actions?.canApprove == true || chore.actions?.canReject == true || requestedApproval != nil {
                    Section("Actions") {
                        if chore.actions?.canComplete == true, let occurrence = chore.occurrence {
                            Button("Complete chore") { Task { await viewModel.perform(.complete(occurrence.id)) } }
                        }

                        if let requestedApproval, chore.pendingCompletion?.id != requestedApproval || chore.actions?.canApprove != true {
                            Text("chore.approval.unavailable").foregroundStyle(.secondary)
                        }
                        if let completion = chore.pendingCompletion, requestedApproval == nil || requestedApproval == completion.id {
                            if chore.actions?.canApprove == true {
                                Button("Approve completion") { Task { await viewModel.perform(.approve(completion.id)) } }
                            }
                            if chore.actions?.canReject == true {
                                Button("Reject completion", role: .destructive) { Task { await viewModel.perform(.reject(completion.id)) } }
                            }
                        }
                        if viewModel.isActing { ProgressView() }
                    }
                    .disabled(viewModel.isBusy)
                }
                Section("Assigned members") {
                    if viewModel.canAssignMembers {
                        Button("Change assigned members") { showsAssignments = true }
                            .disabled(viewModel.isBusy)
                    }
                    if chore.assignedMembers.isEmpty { Text("Unassigned").foregroundStyle(.secondary) }
                    ForEach(chore.assignedMembers) { member in
                        HStack {
                            AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl, userID: member.userId, size: 36)
                            HouseholdMemberNameView(member: member, isCurrentUser: member.userId == appState.currentUserId)
                        }
                    }
                }
                
                let completed = chore.completions?.filter { $0.status == "APPROVED" } ?? []
                if !completed.isEmpty {
                    Section("Completion history") {
                        DisclosureGroup("Previous completions") {
                            ForEach(completed) { submission in completionInfo(submission) }
                        }
                    }
                }
                if let household = viewModel.household {
                    if household.me.householdRole.permissions.contains(.choreUpdate),
                       chore.occurrence == nil || chore.occurrence?.occurrenceStatus == .pending || chore.occurrence?.occurrenceStatus == .inProgress {
                        Button("Edit chore") { editing = true }
                    }
                    if household.me.householdRole.permissions.contains(.choreDelete) {
                        Button("Delete chore", role: .destructive) { confirmingDeletion = true }
                    }
                }
            }
        }
        .navigationTitle(viewModel.chore?.title ?? "Chore")
        .navigationBarTitleDisplayMode(.inline)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .overlay {
            if viewModel.isLoading && viewModel.chore == nil {
                ProgressView()
            }
        }
        .task(id: container.serverEvents.choreRevision) { await viewModel.load() }
        .onChange(of: viewModel.chore?.version) { old, new in
            if let old, let new, old != new { container.serverEvents.choresChanged() }
        }
        .sheet(isPresented: $editing, onDismiss: { Task { await viewModel.load() } }) {
            if let chore = viewModel.chore, let household = viewModel.household {
                NavigationStack {
                    CreateChoreView(viewModel: CreateChoreViewModel(household: household,
                        repository: container.choreRepository, editing: chore), showsCancel: true)
                }
            }
        }
        .confirmationDialog("Delete this chore and its completion history?", isPresented: $confirmingDeletion) {
            Button("Delete chore", role: .destructive) {
                Task { if await viewModel.delete() { container.serverEvents.choresChanged(); dismiss() } }
            }
        }
        .sheet(isPresented: $showsAssignments) { ChoreAssigneePickerView(viewModel: viewModel) }
        .refreshable { await viewModel.load() }
        .alert("Unable to update chore", isPresented: Binding(
            get: { viewModel.errorMessage != nil && !showsAssignments }, set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) { viewModel.errorMessage = nil }
        } message: { Text(viewModel.errorMessage ?? "") }
    }
    
    @ViewBuilder private func completionInfo(_ completion: ChoreResponse.Completion) -> some View {
        VStack(alignment: .leading) {
            if let member = (viewModel.household?.members ?? []).first(where: { $0.id == completion.completedByHouseholdMemberId }) ?? viewModel.chore?.assignedMembers.first(where: { $0.id == completion.completedByHouseholdMemberId }) {
                Text(member.nickname ?? "\(member.firstName) \(member.lastName)").font(.headline)
            } else { Text("Household member") }
            if let date = completion.submittedAt { Text(date.formatted()).foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private func occurrenceDetails(_ occurrence: ChoreResponse.Occurrence) -> some View {
        LabeledContent("Status") {
            ChoreStatusCapsule(status: viewModel.chore?.isOnDemand == true && occurrence.occurrenceStatus == .pending ? .inProgress : occurrence.occurrenceStatus)
        }
        if let scheduled = occurrence.scheduledAt {
            LabeledContent("Scheduled", value: scheduled.formatted(date: .abbreviated, time: .shortened))
        }
        if let due = occurrence.dueAt {
            LabeledContent("Due", value: due.formatted(date: .abbreviated, time: .shortened))
        }
    }
}

#Preview {
    NavigationStack {
        ChoreDetailView(viewModel: ChoreDetailViewModel(choreId: UUID(), repository: PreviewChoreRepository(), householdRepository: PreviewHouseholdRepository()))
    }
    .environment(AppState())
}
