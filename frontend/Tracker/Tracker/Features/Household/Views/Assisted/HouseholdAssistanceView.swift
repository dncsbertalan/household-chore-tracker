import SwiftUI

/// A short guided setup: a few questions, then an editable household drafted by the assistant.
struct HouseholdAssistanceView: View {
    let suggestionRepository: any HouseholdSuggestionRepositoryProtocol
    let householdRepository: any HouseholdRepositoryProtocol
    let choreRepository: any ChoreRepositoryProtocol
    /// Called with the new household's ID once it and its starter chores exist.
    let onCreated: (UUID) -> Void

    enum Step: Int, CaseIterable, Comparable {
        case situation, people, pets, home, notes, generating, review
        static func < (lhs: Step, rhs: Step) -> Bool { lhs.rawValue < rhs.rawValue }
        /// The questions, which the progress capsules count.
        static let questions: [Step] = [.situation, .people, .pets, .home, .notes]
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var step = Step.situation
    @State private var isMovingForward = true
    @State private var answers = HouseholdSuggestionRequest()
    @State private var draft: HouseholdDraft?
    @State private var highlightsDraft = false
    @State private var keys = IdempotencyKeys()
    @State private var generation: Task<Void, Never>?
    @State private var isCreating = false
    @State private var householdCreated = false
    @State private var createdChores: Set<UUID> = []
    @State private var errorMessage: String?
    @State private var failedChoreCount = 0

    /// The key for drafts. "Try again" gives a fresh one, so the server drafts anew instead of replaying.
    private static let suggestionKeyId = UUID()
    @State private var attempt = 0

    var body: some View {
        ScrollView {
            content
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.lg)
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: isMovingForward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: isMovingForward ? .leading : .trailing).combined(with: .opacity)))
        }
        .scrollDismissesKeyboard(.interactively)
        .background(alignment: .top) { backdrop }
        .background(Theme.Colors.groupedBackground)
        .safeAreaBar(edge: .bottom) { actions }
        .navigationTitle(step == .review ? "Review household" : "")
        .navigationBarTitleDisplayMode(.inline)
        .smoothScrollEdges(includingBottom: true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { generation?.cancel(); dismiss() } label: { Label("common.cancel", systemImage: "xmark") }
                    .disabled(isCreating)
            }
            if step < .generating {
                ToolbarItem(placement: .principal) {
                    AssistanceProgress(current: step.rawValue, count: Step.questions.count)
                }
            }
        }
        .interactiveDismissDisabled(isCreating || householdCreated || draft != nil)
        .sensoryFeedback(.success, trigger: step) { _, new in new == .review }
        .alert("Unable to draft household", isPresented: Binding(
            get: { errorMessage != nil && step != .review }, set: { if !$0 { errorMessage = nil } }
        )) { Button("common.ok", role: .cancel) { errorMessage = nil } } message: { Text(errorMessage ?? "") }
        .alert("Unable to create household", isPresented: Binding(
            get: { errorMessage != nil && step == .review }, set: { if !$0 { errorMessage = nil } }
        )) { Button("common.ok", role: .cancel) { errorMessage = nil } } message: { Text(errorMessage ?? "") }
        .alert("Some chores were not added", isPresented: Binding(
            get: { failedChoreCount > 0 }, set: { if !$0 { failedChoreCount = 0 } }
        )) {
            Button("Try again") { Task { await create() } }
            Button("Skip them", role: .cancel) { finish() }
        } message: {
            Text("The household was created, but \(failedChoreCount) starter chores could not be added. You can add them later too.")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .situation: SituationStep(answers: $answers) { go(to: .people) }
        case .people: PeopleStep(answers: $answers)
        case .pets: PetsStep(answers: $answers)
        case .home: HomeStep(answers: $answers)
        case .notes: NotesStep(answers: $answers)
        case .generating: GeneratingStep()
        case .review:
            if let draft = Binding($draft) {
                HouseholdDraftReview(draft: draft, householdCreated: householdCreated, highlights: highlightsDraft)
                    .disabled(isCreating)
            }
        }
    }

    /// A soft wash of the assistant's colors behind the top of every step.
    private var backdrop: some View {
        LinearGradient(colors: Theme.Colors.intelligence.map { $0.opacity(0.18) }, startPoint: .topLeading, endPoint: .topTrailing)
            .frame(height: 320)
            .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: Theme.Spacing.md) {
            switch step {
            case .situation, .generating:
                EmptyView()
            case .people, .pets, .home:
                backButton
                Button { go(to: Step(rawValue: step.rawValue + 1) ?? .notes) } label: {
                    Label("Continue", systemImage: "arrow.right").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
            case .notes:
                backButton
                Button { generate() } label: {
                    Label("Create my household", systemImage: "sparkles").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .disabled(answers.notes.count > 500)
                .intelligenceGlow(true, cornerRadius: Theme.CornerRadius.full)
            case .review:
                Button { generate(fresh: true) } label: {
                    Label("Try again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.glass)
                .disabled(isCreating || householdCreated)
                Button { Task { await create() } } label: {
                    Group {
                        if isCreating { ShimmeringText(text: "Creating…") }
                        else { Label("household.create", systemImage: "checkmark") }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .disabled(isCreating || draft?.isValid != true)
                .accessibilityIdentifier("createAssistedHousehold")
            }
        }
        .controlSize(.large)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.sm)
    }

    private var backButton: some View {
        Button { go(to: Step(rawValue: step.rawValue - 1) ?? .situation) } label: {
            Label("Back", systemImage: "chevron.left").labelStyle(.iconOnly)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
    }

    private func go(to next: Step) {
        isMovingForward = next > step
        withAnimation(.smooth(duration: 0.45)) { step = next }
    }

    private func generate(fresh: Bool = false) {
        if fresh { attempt += 1 }
        var request = answers.normalized
        request.language = locale.language.languageCode?.identifier ?? "en"
        // A retry of the same answers reuses the key, so the server can answer it from its receipt.
        let key = keys.key(for: Self.suggestionKeyId, body: Keyed(request: request, attempt: attempt))
        let previous = step
        go(to: .generating)
        generation = Task {
            do {
                let suggestion = try await suggestionRepository.suggest(request, idempotencyKey: key)
                try Task.checkCancellation()
                draft = HouseholdDraft(suggestion)
                householdCreated = false
                createdChores = []
                go(to: .review)
                highlightsDraft = true
                try? await Task.sleep(for: .seconds(1.8))
                highlightsDraft = false
            } catch is CancellationError {
            } catch {
                errorMessage = error.localizedDescription
                go(to: previous)
            }
        }
    }

    /// Creates the household, then its starter chores. A retry skips what already exists.
    private func create() async {
        guard let draft, draft.isValid, !isCreating else { return }
        isCreating = true
        defer { isCreating = false }
        do {
            if !householdCreated {
                let request = draft.householdRequest
                try await householdRepository.create(request, idempotencyKey: keys.key(for: draft.householdId, body: request))
                householdCreated = true
            }
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        var failed = 0
        let timeZone = TimeZone.current.identifier
        for chore in draft.chores where !createdChores.contains(chore.id) {
            let request = draft.choreRequest(chore, timeZone: timeZone)
            do {
                try await choreRepository.create(request, idempotencyKey: keys.key(for: chore.id, body: request))
                createdChores.insert(chore.id)
            } catch is CancellationError {
                return
            } catch {
                failed += 1
            }
        }
        if failed > 0 { failedChoreCount = failed } else { finish() }
    }

    private func finish() {
        guard let draft else { return }
        onCreated(draft.householdId)
        dismiss()
    }

    private struct Keyed: Equatable { let request: HouseholdSuggestionRequest; let attempt: Int }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        NavigationStack {
            HouseholdAssistanceView(suggestionRepository: PreviewHouseholdSuggestionRepository(),
                                    householdRepository: PreviewHouseholdRepository(),
                                    choreRepository: PreviewChoreRepository()) { _ in }
        }
    }
}
