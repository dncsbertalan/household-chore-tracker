import SwiftUI

struct ChoreCreationBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate / 5
            GeometryReader { geometry in
                ZStack {
                    Color(.systemBackground)
                    ForEach(0..<4) { index in
                        let phase = time + Double(index) * 1.7
                        Circle()
                            .fill([Color.blue, .purple, .pink, .cyan][index].opacity(0.35))
                            .frame(width: geometry.size.width * 1.1)
                            .position(x: geometry.size.width * (0.5 + sin(phase) * 0.35),
                                      y: geometry.size.height * (0.5 + cos(phase * 0.7) * 0.35))
                            .blur(radius: 65)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
