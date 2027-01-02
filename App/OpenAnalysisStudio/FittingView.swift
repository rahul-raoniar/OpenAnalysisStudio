import OASModels
import SwiftUI

/// How far a fit has come: one block for each model that has to be fitted, and the climb that is going on now.
/// How long a model takes is not known in advance, so this counts models and promises no time.
struct FittingView: View {
    let model: AppModel

    var body: some View {
        TimelineView(.periodic(from: model.fittingSince, by: 0.2)) { time in
            let elapsed = max(0, time.date.timeIntervalSince(model.fittingSince))
            // Most fits are over before anyone could read this.
            if elapsed > 0.6 { FittingPanel(progress: model.fitProgress.snapshot, comparison: model.progress, elapsed: elapsed) }
        }
    }
}

struct FittingPanel: View {
    let progress: FitProgress.Snapshot
    let comparison: FittingProgress?
    let elapsed: TimeInterval

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if let comparison {
                        Text("Model \(comparison.position) of \(comparison.count): \(Text(comparison.family.title))").font(.note).foregroundStyle(.secondary)
                    }
                    Text(progress.stage?.activity ?? (progress.plannedCount == 0 ? "Preparing the data" : "Putting the results together"))
                        .font(.headline)
                }
                Spacer()
                if progress.plannedCount > 0 {
                    Text("\(progress.finishedCount) of \(progress.plannedCount) steps done").fontWeight(.medium)
                }
                Text(Duration.seconds(elapsed.rounded(.down)), format: .time(pattern: .minuteSecond))
                    .foregroundStyle(.secondary)
                    .help("Time since the start")
            }
            .monospacedDigit()
            if !progress.stages.isEmpty {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(progress.stages, id: \.self) { stage in
                        StageBlocks(stage: stage, finished: progress.finished[stage, default: 0], count: progress.planned[stage]!,
                                    isCurrent: stage == progress.stage)
                    }
                }
            }
            HStack(spacing: 10) {
                if progress.climb.count > 1 {
                    ClimbLine(values: progress.climb)
                        .stroke(FitProgress.Stage.model.color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .frame(width: 120, height: 26)
                        .accessibilityHidden(true)
                }
                if let value = progress.climb.last {
                    Text("Log-likelihood \(value, format: .number.precision(.fractionLength(2)))")
                }
                if progress.steps > 0 { Text("Iteration \(progress.steps)") }
            }
            .font(.note)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(height: 26)
            .help("The search climbs to the highest log-likelihood. It starts from several places, so the line begins again now and then.")
        }
        .padding(14)
        .background(.background, in: .rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.separator) }
        .accessibilityElement(children: .combine)
    }
}

/// The models of one stage, filled as they are finished.
private struct StageBlocks: View {
    let stage: FitProgress.Stage
    let finished: Int
    let count: Int
    let isCurrent: Bool
    @State private var isBright = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: count > 40 ? 1 : 3) {
                ForEach(0..<count, id: \.self) { k in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(stage.color.opacity(k < finished ? 1 : k == finished && isCurrent ? (isBright ? 0.6 : 0.3) : 0.15))
                }
            }
            .frame(height: 12)
            .animation(.easeOut(duration: 0.3), value: finished)
            HStack(spacing: 4) {
                if finished == count { Image(systemName: "checkmark.circle.fill").foregroundStyle(stage.color) }
                Text(stage.title).foregroundStyle(isCurrent ? .primary : .secondary)
                Text("\(finished)/\(count)").foregroundStyle(.secondary).monospacedDigit()
            }
            .font(.note)
            .lineLimit(1)
        }
        .onAppear {
            guard !reducesMotion else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { isBright = true }
        }
    }
}

/// The latest steps of a climb. The first ones rise so steeply that the rest would look flat, so the scale follows the last 30.
private struct ClimbLine: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        let shown = values.suffix(30), low = shown.min()!, high = shown.max()!, range = max(high - low, 1e-9)
        return Path { path in
            for (k, value) in shown.enumerated() {
                let point = CGPoint(x: rect.minX + rect.width * Double(k) / Double(shown.count - 1), y: rect.maxY - rect.height * (value - low) / range)
                if k == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }
}
