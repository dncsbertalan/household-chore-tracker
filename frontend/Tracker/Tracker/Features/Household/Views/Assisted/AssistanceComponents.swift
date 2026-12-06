import SwiftUI

/// A tappable answer with an illustration, a title and an optional description.
struct AssistanceOptionTile<Option: AssistanceOption>: View {
    let option: Option
    let isSelected: Bool
    var isCompact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: isCompact ? Theme.Spacing.sm : Theme.Spacing.md) {
                HStack(alignment: .top) {
                    OptionIllustration(symbol: option.symbol, tint: option.tint, size: isCompact ? 40 : 56)
                        .symbolEffect(.bounce, value: isSelected)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(option.tint) : AnyShapeStyle(.tertiary))
                        .contentTransition(.symbolEffect(.replace))
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(option.title).font(isCompact ? .subheadline.weight(.semibold) : .headline)
                    if let detail = option.detail, !isCompact {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.primary)
            .padding(isCompact ? Theme.Spacing.md : Theme.Spacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(isSelected ? option.tint.opacity(Theme.Opacity.badge) : Theme.Colors.card,
                        in: RoundedRectangle(cornerRadius: Theme.CornerRadius.xl, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.CornerRadius.xl, style: .continuous)
                    .strokeBorder(isSelected ? option.tint : .clear, lineWidth: 2)
            }
            .scaleEffect(isSelected ? 1 : 0.98)
            .animation(.spring(duration: 0.3, bounce: 0.4), value: isSelected)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A symbol on a soft, colorful blob: a small illustration for an answer.
struct OptionIllustration: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle()
                .fill(tint.opacity(0.25))
                .frame(width: size * 0.45)
                .offset(x: size * 0.28, y: -size * 0.26)
                .blur(radius: size * 0.08)
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The steps of the guided setup as capsules. Finished steps fill with the assistant's rainbow.
struct AssistanceProgress: View {
    let current: Int
    let count: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? AnyShapeStyle(LinearGradient(colors: Theme.Colors.intelligence,
                                                                             startPoint: .leading, endPoint: .trailing))
                                           : AnyShapeStyle(Theme.Colors.fill))
                    .frame(width: index == current ? 28 : 14, height: 6)
            }
        }
        .animation(.smooth, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(min(current + 1, count)) of \(count)"))
    }
}

/// A slowly turning rainbow orb with sparkles: the face of the assistant at the top of each step.
struct IntelligenceOrb: View {
    var isWorking = false
    var size: CGFloat = 72
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let angle = reduceMotion ? 0 : time.truncatingRemainder(dividingBy: isWorking ? 3 : 8) / (isWorking ? 3 : 8) * 360
            let pulse = reduceMotion || !isWorking ? 0 : (sin(time * 2.4) + 1) / 2
            let gradient = AngularGradient(colors: Theme.Colors.intelligence + [Theme.Colors.intelligence[0]],
                                           center: .center, angle: .degrees(angle))
            ZStack {
                Circle().fill(gradient).blur(radius: size * 0.22).opacity(0.7).scaleEffect(1 + pulse * 0.15)
                Circle().fill(gradient)
                Circle().fill(.white.opacity(0.25)).padding(size * 0.12).blur(radius: size * 0.1)
                Image(systemName: "sparkles")
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.pulse, isActive: isWorking && !reduceMotion)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The heading of a question: a title in the assistant's colors and a short explanation.
struct QuestionHeader: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(title)
                .font(.title.bold())
                .foregroundStyle(LinearGradient(colors: [Theme.Colors.intelligence[2], Theme.Colors.intelligence[0], Theme.Colors.intelligence[3]],
                                                startPoint: .leading, endPoint: .trailing))
            Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.xl) {
        IntelligenceOrb(isWorking: true)
        AssistanceProgress(current: 2, count: 5)
        QuestionHeader(title: "Who lives here?", subtitle: "Pick the one that fits best.")
        HStack {
            AssistanceOptionTile(option: HouseholdSuggestionRequest.Situation.family, isSelected: true) {}
            AssistanceOptionTile(option: HouseholdSuggestionRequest.Situation.students, isSelected: false) {}
        }
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding()
    .background(Theme.Colors.groupedBackground)
}
