import SwiftUI

private let twoColumns = [GridItem(.flexible(), spacing: Theme.Spacing.md), GridItem(.flexible(), spacing: Theme.Spacing.md)]
private let threeColumns = Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.md), count: 3)

/// Who lives in the household. Picking an answer moves on by itself.
struct SituationStep: View {
    @Binding var answers: HouseholdSuggestionRequest
    let onPick: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            QuestionHeader(title: "Who lives here?", subtitle: "Pick the one that fits best. The assistant shapes roles and chores around it.")
            LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.md) {
                ForEach(HouseholdSuggestionRequest.Situation.allCases) { situation in
                    AssistanceOptionTile(option: situation, isSelected: answers.situation == situation) {
                        if answers.situation != situation { answers.peopleCount = situation.typicalPeopleCount }
                        answers.situation = situation
                        onPick()
                    }
                }
            }
        }
    }
}

/// How many people, and whether there are kids.
struct PeopleStep: View {
    @Binding var answers: HouseholdSuggestionRequest

    var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            QuestionHeader(title: "How many people?", subtitle: "Count everyone who shares the chores, including you.")
            VStack(spacing: Theme.Spacing.lg) {
                peopleRow
                HStack {
                    Text("\(answers.peopleCount) people")
                        .font(.title2.bold())
                        .contentTransition(.numericText(value: Double(answers.peopleCount)))
                    Spacer()
                    Stepper("Number of people", value: $answers.peopleCount, in: 1...20).labelsHidden()
                }
            }
            .cardStyle()
            .animation(.spring(duration: 0.35, bounce: 0.35), value: answers.peopleCount)

            if answers.asksAboutKids {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    Text("Any kids? Pick all that apply.").font(.headline)
                    LazyVGrid(columns: threeColumns, spacing: Theme.Spacing.md) {
                        ForEach(HouseholdSuggestionRequest.KidAge.allCases) { age in
                            AssistanceOptionTile(option: age, isSelected: answers.kids.contains(age), isCompact: true) {
                                answers.kids.toggle(age)
                            }
                        }
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    /// One figure per person, each in a different color.
    private var peopleRow: some View {
        let shown = min(answers.peopleCount, 8)
        return HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<shown, id: \.self) { index in
                Image(systemName: "person.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(Theme.Colors.intelligence[index % Theme.Colors.intelligence.count].gradient)
                    .transition(.scale.combined(with: .opacity))
            }
            if answers.peopleCount > shown {
                Text("+\(answers.peopleCount - shown)").font(.title3.bold()).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 40)
        .accessibilityHidden(true)
    }
}

/// Pets, which bring their own chores.
struct PetsStep: View {
    @Binding var answers: HouseholdSuggestionRequest

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            QuestionHeader(title: "Any pets?", subtitle: "Pets come with their own routines. No pets? Just continue.")
            LazyVGrid(columns: threeColumns, spacing: Theme.Spacing.md) {
                ForEach(HouseholdSuggestionRequest.Pet.allCases) { pet in
                    AssistanceOptionTile(option: pet, isSelected: answers.pets.contains(pet), isCompact: true) {
                        answers.pets.toggle(pet)
                    }
                }
            }
        }
    }
}

/// The kind of home and what the household wants help with.
struct HomeStep: View {
    @Binding var answers: HouseholdSuggestionRequest

    var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            VStack(spacing: Theme.Spacing.xl) {
                QuestionHeader(title: "What is your home like?", subtitle: "A garden or a shared kitchen changes what needs doing.")
                LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.md) {
                    ForEach(HouseholdSuggestionRequest.Home.allCases) { home in
                        AssistanceOptionTile(option: home, isSelected: answers.home == home, isCompact: true) {
                            answers.home = home
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                Text("What should the chores focus on?").font(.headline)
                LazyVGrid(columns: twoColumns, spacing: Theme.Spacing.sm) {
                    ForEach(HouseholdSuggestionRequest.Focus.allCases) { focus in
                        FocusChip(focus: focus, isSelected: answers.focus.contains(focus)) { answers.focus.toggle(focus) }
                    }
                }
            }
        }
    }
}

private struct FocusChip: View {
    let focus: HouseholdSuggestionRequest.Focus
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { Text(focus.title).lineLimit(1).minimumScaleFactor(0.8) } icon: {
                Image(systemName: focus.symbol).foregroundStyle(isSelected ? .white : focus.tint)
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isSelected ? .white : .primary)
            .padding(.horizontal, Theme.Spacing.md)
            .padding(.vertical, Theme.Spacing.sm + Theme.Spacing.xxs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? AnyShapeStyle(focus.tint.gradient) : AnyShapeStyle(Theme.Colors.card), in: Capsule())
            .animation(.smooth(duration: 0.25), value: isSelected)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Anything else, in the user's own words, and a recap of the answers.
struct NotesStep: View {
    @Binding var answers: HouseholdSuggestionRequest
    @FocusState private var isEditing: Bool

    private static let examples = [
        String(localized: "We both work late on weekdays"), String(localized: "Our son is 8 and loves helping"),
        String(localized: "We share one bathroom"),
    ]

    var body: some View {
        VStack(spacing: Theme.Spacing.xl) {
            QuestionHeader(title: "Anything else?", subtitle: "Optional. Schedules, allergies, who likes what: the assistant takes it into account.")
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                TextField("For example: we have a big balcony with plants", text: $answers.notes, axis: .vertical)
                    .lineLimit(3...6)
                    .focused($isEditing)
                HStack {
                    Spacer()
                    Text("\(answers.notes.count)/500")
                        .font(.caption2).monospacedDigit()
                        .foregroundStyle(answers.notes.count > 500 ? Theme.Colors.danger : .secondary)
                }
            }
            .cardStyle()
            .intelligenceGlow(isEditing)

            if answers.notes.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.sm) {
                        ForEach(Self.examples, id: \.self) { example in
                            Button { answers.notes = example } label: { Text(example).font(.footnote) }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                        }
                    }
                }
                .scrollClipDisabled()
                .transition(.opacity)
            }

            recap
        }
    }

    /// The answers so far, as small colored tags.
    private var recap: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Your answers").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: Theme.Spacing.sm)], alignment: .leading, spacing: Theme.Spacing.sm) {
                tag(answers.situation)
                tag(Text("\(answers.peopleCount) people"), symbol: "person.2.fill", tint: .blue)
                ForEach(answers.asksAboutKids ? HouseholdSuggestionRequest.KidAge.allCases.filter(answers.kids.contains) : []) { tag($0) }
                ForEach(HouseholdSuggestionRequest.Pet.allCases.filter(answers.pets.contains)) { tag($0) }
                tag(answers.home)
                ForEach(HouseholdSuggestionRequest.Focus.allCases.filter(answers.focus.contains)) { tag($0) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func tag(_ option: some AssistanceOption) -> some View {
        tag(Text(option.title), symbol: option.symbol, tint: option.tint)
    }

    private func tag(_ text: Text, symbol: String, tint: Color) -> some View {
        Label { text.lineLimit(1) } icon: { Image(systemName: symbol) }
            .font(.caption.weight(.medium))
            .foregroundStyle(tint)
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xs)
            .background(tint.opacity(Theme.Opacity.badge), in: Capsule())
    }
}

/// Shown while the assistant drafts the household.
struct GeneratingStep: View {
    @State private var stage = 0

    private static let stages: [LocalizedStringKey] = [
        "Reading your answers…", "Thinking about routines…", "Choosing roles…", "Picking starter chores…", "Naming your household…",
    ]

    var body: some View {
        VStack(spacing: Theme.Spacing.xxl) {
            IntelligenceOrb(isWorking: true, size: 112)
                .padding(.top, Theme.Spacing.xxl)
            ShimmeringText(text: Self.stages[stage % Self.stages.count])
                .font(.headline)
                .contentTransition(.opacity)
                .id(stage)
                .transition(.blurReplace)
            VStack(spacing: Theme.Spacing.md) {
                ForEach([0.55, 0.8, 0.7], id: \.self) { width in
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        RoundedRectangle(cornerRadius: Theme.CornerRadius.xs).fill(Theme.Colors.fill)
                            .frame(height: Theme.Spacing.md)
                            .containerRelativeFrame(.horizontal) { length, _ in length * width }
                        RoundedRectangle(cornerRadius: Theme.CornerRadius.xs).fill(Theme.Colors.fill)
                            .frame(height: Theme.Spacing.sm)
                            .containerRelativeFrame(.horizontal) { length, _ in length * width * 0.6 }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()
                    .intelligenceGlow(true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Self.stages[stage % Self.stages.count]))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                withAnimation(.smooth) { stage += 1 }
            }
        }
    }
}
