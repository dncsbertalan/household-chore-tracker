import SwiftUI

extension Theme.Colors {
    /// Rainbow used on the edges of elements while the assistant is working.
    static let intelligence: [Color] = [
        Color(red: 0.74, green: 0.51, blue: 0.95), Color(red: 0.96, green: 0.73, blue: 0.92),
        Color(red: 0.55, green: 0.62, blue: 1.00), Color(red: 1.00, green: 0.40, blue: 0.47),
        Color(red: 1.00, green: 0.73, blue: 0.44), Color(red: 0.78, green: 0.53, blue: 1.00),
    ]
}

/// A soft rainbow wash fading down from the top of an assistant screen; place it with `.background(alignment: .top)`.
struct IntelligenceBackdrop: View {
    var body: some View {
        LinearGradient(colors: Theme.Colors.intelligence.map { $0.opacity(0.18) }, startPoint: .topLeading, endPoint: .topTrailing)
            .frame(height: 320)
            .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// A rainbow that runs around the edge of a rounded shape, like Apple's Image Playground.
/// Only the edge is colored: the content inside stays readable.
private struct IntelligenceGlow: ViewModifier {
    let isActive: Bool
    let cornerRadius: CGFloat
    var lineWidth: CGFloat = 2.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay {
            if isActive {
                TimelineView(.animation(paused: reduceMotion)) { timeline in
                    let angle = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4) / 4 * 360
                    let pulse = reduceMotion ? 0.5 : (sin(timeline.date.timeIntervalSinceReferenceDate * 2) + 1) / 2
                    let gradient = AngularGradient(colors: Theme.Colors.intelligence + [Theme.Colors.intelligence[0]],
                                                   center: .center, angle: .degrees(angle))
                    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    ZStack {
                        // Soft outer glow, then a crisp edge on top.
                        shape.strokeBorder(gradient, lineWidth: lineWidth * 4).blur(radius: 12 + pulse * 6).opacity(0.55)
                        shape.strokeBorder(gradient, lineWidth: lineWidth * 2).blur(radius: 4).opacity(0.8)
                        shape.strokeBorder(gradient, lineWidth: lineWidth)
                    }
                    // Keep the glow on the edge: it may bleed outward, never over the content.
                    .mask {
                        shape.inset(by: -40).fill(.black)
                            .overlay(shape.inset(by: lineWidth * 3).fill(.black).blendMode(.destinationOut))
                            .compositingGroup()
                    }
                }
                .allowsHitTesting(false)
                .transition(.opacity)
                .accessibilityHidden(true)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: isActive)
    }
}

extension View {
    /// Runs an animated rainbow around the edge of the view while `isActive` is true.
    func intelligenceGlow(_ isActive: Bool, cornerRadius: CGFloat = Theme.CornerRadius.xl) -> some View {
        modifier(IntelligenceGlow(isActive: isActive, cornerRadius: cornerRadius))
    }
}

/// Text that a soft highlight sweeps across, for "working on it" captions.
struct ShimmeringText: View {
    let text: LocalizedStringKey
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    var body: some View {
        Text(text)
            .foregroundStyle(.secondary)
            .overlay {
                if !reduceMotion {
                    GeometryReader { geometry in
                        LinearGradient(colors: [.clear, .white.opacity(0.9), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: geometry.size.width / 2)
                            .offset(x: phase * geometry.size.width * 1.5)
                    }
                    .mask(Text(text))
                    .blendMode(.plusLighter)
                }
            }
            .onAppear {
                withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) { phase = 1 }
            }
    }
}
