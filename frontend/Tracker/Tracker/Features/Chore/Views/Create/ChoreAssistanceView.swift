import SwiftUI

/// Turns a free-text description into a suggested chore the user can review before creating.
struct ChoreAssistanceView: View {
    @State private var viewModel: ChoreAssistanceViewModel
    let choreRepository: any ChoreRepositoryProtocol
    @Environment(\.dismiss) private var dismiss

    init(viewModel: ChoreAssistanceViewModel, choreRepository: any ChoreRepositoryProtocol) {
        _viewModel = State(initialValue: viewModel)
        self.choreRepository = choreRepository
    }

    var body: some View {
        Form {
            Section {
                TextField("What needs to be done?", text: $viewModel.description, axis: .vertical)
                    .lineLimit(4...8)
                    .disabled(viewModel.isGenerating)
            } header: { Text("Describe your chore") } footer: {
                Text("Describe the task, timing, and who might help. Relevant household chores, visible members, and recent completion activity are used to suggest a draft. Review it before creating.")
            }
            if viewModel.isGenerating {
                Section {
                    HStack(spacing: Theme.Spacing.md) {
                        ProgressView()
                        Text("Preparing your chore suggestion…")
                    }
                    Text("Considering your request and household context.").foregroundStyle(.secondary)
                }
            } else {
                Button { Task { await viewModel.generate() } } label: {
                    Label("Generate suggestion", systemImage: "sparkles")
                }
                .disabled(!viewModel.canGenerate)
            }
            if let draft = viewModel.suggestion {
                Section("Suggested chore") {
                    VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                        Text(draft.title).font(.headline)
                        if let description = draft.description { Text(description) }
                        LabeledContent("Type", value: draft.pattern.label)
                        if let date = draft.scheduledAt { LabeledContent("Scheduled", value: date.formatted()) }
                        if let date = draft.dueAt { LabeledContent("Due", value: date.formatted()) }
                        ForEach(viewModel.household.members.filter { draft.assignedMemberIds.contains($0.id) }) { member in
                            HouseholdMemberNameView(member: member, isCurrentUser: member.id == viewModel.household.me.id)
                        }
                        Text(draft.explanation).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .listRowBackground(ChoreCreationBackground().clipped())
                    NavigationLink("Review and create") {
                        CreateChoreView(viewModel: CreateChoreViewModel(household: viewModel.household,
                            repository: choreRepository, suggestion: draft), onCreated: { dismiss() })
                    }
                }
            }
        }
        .navigationTitle("Create with help")
        .navigationBarTitleDisplayMode(.inline)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                    .disabled(viewModel.isGenerating)
            }
        }
        .interactiveDismissDisabled(viewModel.isGenerating)
        .alert("Unable to generate chore", isPresented: Binding(
            get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } }
        )) { Button("common.ok", role: .cancel) { viewModel.errorMessage = nil } }
        message: { Text(viewModel.errorMessage ?? "") }
    }
}

#Preview {
    NavigationStack {
        ChoreAssistanceView(viewModel: ChoreAssistanceViewModel(household: .mockData,
            repository: PreviewChoreSuggestionRepository()), choreRepository: PreviewChoreRepository())
    }
}
