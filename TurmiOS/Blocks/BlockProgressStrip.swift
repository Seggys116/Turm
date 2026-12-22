import SwiftTerm
import SwiftUI

struct BlockProgressStrip: View {
    let report: Terminal.ProgressReport

    var body: some View {
        ZStack {
            Rectangle().fill(Chrome.subtleDivider)
            if report.state == .indeterminate {
                TimelineView(.animation) { timeline in
                    let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
                    ProgressSpan(start: 1.25 * phase - 0.25, end: 1.25 * phase).fill(color)
                }
            } else {
                ProgressSpan(start: 0, end: Double(report.progress ?? 0) / 100).fill(color)
            }
        }
        .frame(height: 2)
    }

    private var color: SwiftUI.Color {
        switch report.state {
        case .error: Chrome.failure
        case .pause: Chrome.secondaryText
        default: SwiftUI.Color(BlockTheme.added)
        }
    }
}

// a shape rather than a GeometryReader, which kept its first width when the glass bar around it changed size
private struct ProgressSpan: Shape {
    let start: Double
    let end: Double

    func path(in rect: CGRect) -> Path {
        let from = min(max(start, 0), 1)
        let to = min(max(end, from), 1)
        return Path(CGRect(x: rect.minX + rect.width * from, y: rect.minY, width: rect.width * (to - from), height: rect.height))
    }
}
