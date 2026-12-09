import SwiftUI

/// Turns a free-text description into a suggested chore the user can review before creating.
struct ChoreAssistanceView: View {
    @State private var viewModel: ChoreAssistanceViewModel
    let choreRepository: any ChoreRepositoryProtocol
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isEditing: Bool
    @State private var stage = 0
    /// Briefly lights up the edge of a fresh suggestion.
    @State private var highlightsSuggestion = false

    init(viewModel: ChoreAssistanceViewModel, choreRepository: any ChoreRepositoryProtocol) {
        _viewModel = State(initialValue: viewModel)
        self.choreRepository = choreRepository
    }

    private static let stages: [LocalizedStringKey] = [
        "Reading your request…", "Looking at the details…", "Checking your household…", "Picking a schedule…", "Drafting the chore…",
    ]
    private static let examples = [
        String(localized: "Water the plants every 3 days"), String(localized: "Take out the trash on Monday evenings"),
        String(localized: "Deep clean the bathroom this weekend"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xxl) {
                header
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    promptCard
                    if viewModel.description.isEmpty && viewModel.photo == nil && !viewModel.isGenerating { examples }
                }
                if viewModel.isGenerating {
                    ChoreSuggestionPlaceholder(stage: Self.stages[stage % Self.stages.count])
                        .intelligenceGlow(true)
                        .transition(.blurReplace)
                } else if let draft = viewModel.suggestion {
                    VStack(spacing: Theme.Spacing.md) {
                        ChoreSuggestionCard(suggestion: draft, household: viewModel.household)
                            .intelligenceGlow(highlightsSuggestion)
                        Text("Nothing is saved yet. You can change any detail on the next screen.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .transition(.blurReplace)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.lg)
            .animation(.smooth(duration: 0.45), value: viewModel.isGenerating)
            .animation(.smooth(duration: 0.45), value: viewModel.suggestion?.title)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(alignment: .top) { IntelligenceBackdrop() }
        .background(Theme.Colors.groupedBackground)
        .safeAreaBar(edge: .bottom) { actions }
        .navigationTitle("Create with help")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges(includingBottom: true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { dismiss() } label: { Label("Cancel", systemImage: "xmark") }
                    .disabled(viewModel.isGenerating)
            }
        }
        .interactiveDismissDisabled(viewModel.isGenerating)
        .sensoryFeedback(.success, trigger: viewModel.suggestion?.title) { _, new in new != nil }
        .task(id: viewModel.isGenerating) { await cycleStages() }
        .alert("Unable to generate chore", isPresented: Binding(
            get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } }
        )) { Button("common.ok", role: .cancel) { viewModel.errorMessage = nil } }
        message: { Text(viewModel.errorMessage ?? "") }
    }

    private var header: some View {
        VStack(spacing: Theme.Spacing.md) {
            IconTile(systemImage: "sparkles", tint: Theme.Colors.brand)
                .intelligenceGlow(viewModel.isGenerating, cornerRadius: Theme.CornerRadius.xxl)
            VStack(spacing: Theme.Spacing.xs) {
                Text("Describe a chore").font(.title2.bold())
                Text("Say what needs doing, when, and who could help, or add a photo of the task. The assistant drafts the chore using \(viewModel.household.name)'s members and recent activity.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            TextField(viewModel.photo == nil ? "For example: Someone should vacuum the living room every Saturday morning"
                                             : "Anything to add? For example: by Friday, and Anna should do it",
                      text: $viewModel.description, axis: .vertical)
                .lineLimit(3...8)
                .focused($isEditing)
                .disabled(viewModel.isGenerating)
            HStack(alignment: .bottom) {
                ChorePhotoAttachment(photo: $viewModel.photo, isWorking: viewModel.isGenerating)
                Spacer()
                Text("\(viewModel.description.count)/2000")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(viewModel.description.count > 2000 ? Theme.Colors.danger : .secondary)
            }
        }
        .cardStyle()
        .intelligenceGlow(viewModel.isGenerating)
    }

    /// Tappable starting points, shown while the prompt is empty.
    private var examples: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.sm) {
                ForEach(Self.examples, id: \.self) { example in
                    Button { viewModel.description = example } label: {
                        Text(example).font(.footnote)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                }
            }
        }
        .scrollClipDisabled()
    }

    private var actions: some View {
        VStack(spacing: Theme.Spacing.sm) {
            if let draft = viewModel.suggestion, !viewModel.isGenerating {
                NavigationLink {
                    CreateChoreView(viewModel: CreateChoreViewModel(household: viewModel.household,
                        repository: choreRepository, suggestion: draft), onCreated: { dismiss() })
                } label: {
                    Label("Review and create", systemImage: "checkmark").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
            }
            Button { generate() } label: {
                Group {
                    if viewModel.isGenerating {
                        ShimmeringText(text: "Working on it…")
                    } else {
                        Label(viewModel.suggestion == nil ? "Generate suggestion" : "Try another suggestion",
                              systemImage: viewModel.suggestion == nil ? "sparkles" : "arrow.clockwise")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(viewModel.suggestion == nil ? AnyPrimitiveButtonStyle(.glassProminent) : AnyPrimitiveButtonStyle(.glass))
            .controlSize(.large)
            .disabled(!viewModel.canGenerate)
            .intelligenceGlow(viewModel.isGenerating, cornerRadius: Theme.CornerRadius.full)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.sm)
    }

    private func generate() {
        isEditing = false
        highlightsSuggestion = false
        Task {
            await viewModel.generate()
            guard viewModel.suggestion != nil else { return }
            highlightsSuggestion = true
            try? await Task.sleep(for: .seconds(1.6))
            highlightsSuggestion = false
        }
    }

    private func cycleStages() async {
        stage = 0
        guard viewModel.isGenerating else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation { stage += 1 }
        }
    }
}

/// Type-erases a primitive button style, so a button can switch between styles.
private struct AnyPrimitiveButtonStyle: PrimitiveButtonStyle {
    private let make: (Configuration) -> AnyView
    init(_ style: some PrimitiveButtonStyle) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

#Preview {
    NavigationStack {
        ChoreAssistanceView(viewModel: ChoreAssistanceViewModel(household: .mockData,
            repository: PreviewChoreSuggestionRepository()), choreRepository: PreviewChoreRepository())
    }
}
