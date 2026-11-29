//
//  MuscleHeatmapCardView.swift
//  SetDeckFeatureStats
//
//  Created by Nick Molargik on 1/9/26.
//

#if os(iOS)
import SwiftUI
import SetDeckCore
import SetDeckDesignSystem
import SetDeckFeatureShared

struct MuscleHeatmapCardView: View {
    let muscleVolumes: [MuscleGroup: Double]

    private var maxVolume: Double {
        muscleVolumes.values.max() ?? 1
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Muscle Heatmap", systemImage: "figure.stand")
                .font(.headline)
                .foregroundStyle(.primary)

            Text("This week's training intensity by muscle group")
                .font(.caption)
                .foregroundStyle(.secondary)

            // At accessibility sizes the legend drops under the figures so its text can wrap.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(spacing: 24))
            layout {
                HStack(spacing: 24) {
                    // Front view
                    VStack(spacing: 4) {
                        Text("Front")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        BodyFrontView(muscleVolumes: muscleVolumes, maxVolume: maxVolume)
                            .frame(width: 100, height: 200)
                    }

                    // Back view
                    VStack(spacing: 4) {
                        Text("Back")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        BodyBackView(muscleVolumes: muscleVolumes, maxVolume: maxVolume)
                            .frame(width: 100, height: 200)
                    }
                }

                // Legend
                VStack(alignment: .leading, spacing: 8) {
                    Text("Intensity")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    ForEach(HeatLevel.legendOrder, id: \.self) { level in
                        HStack(spacing: 6) {
                            HeatSwatch(level: level)
                                .frame(width: 14, height: 14)
                                .accessibilityHidden(true)
                            Text(level.label)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    // Top trained muscles, each with its level in words (not colour alone)
                    if !topMuscles.isEmpty {
                        Text("Most Trained")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)

                        ForEach(topMuscles.prefix(3), id: \.0) { muscle, volume in
                            Text("\(muscle.displayName), \(HeatLevel(intensity: maxVolume > 0 ? volume / maxVolume : 0).label)")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundStyle(.primary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
        )
    }

    private var topMuscles: [(MuscleGroup, Double)] {
        muscleVolumes
            .filter { $0.key != .fullBody && $0.key != .cardio }
            .sorted { $0.value > $1.value }
    }
}

// MARK: - Heat level (colour + pattern + words)

/// One level of weekly intensity. Colour is never the only cue: each level also has its own
/// fill pattern (none, dots, diagonal lines, cross-hatch) and a name that VoiceOver reads.
enum HeatLevel: Hashable {
    case none, low, medium, high

    static let legendOrder: [HeatLevel] = [.high, .medium, .low, .none]

    init(intensity: Double) {
        if intensity < 0.01 { self = .none }
        else if intensity < 0.33 { self = .low }
        else if intensity < 0.66 { self = .medium }
        else { self = .high }
    }

    var label: String {
        switch self {
        case .none: String(localized: "None")
        case .low: String(localized: "Low")
        case .medium: String(localized: "Medium")
        case .high: String(localized: "High")
        }
    }

    var color: Color {
        switch self {
        case .none: Color.gray.opacity(0.2)
        case .low: Color.yellow.opacity(0.6)
        case .medium: Color.orange.opacity(0.7)
        case .high: Color.red.opacity(0.8)
        }
    }

    /// Fills `path` with the level's colour, then lays its pattern over the top.
    func draw(_ path: Path, in context: GraphicsContext) {
        context.fill(path, with: .color(color))
        guard self != .none else { return }
        var clipped = context
        clipped.clip(to: path)
        let bounds = path.boundingRect
        let ink = GraphicsContext.Shading.color(.black.opacity(0.55))
        switch self {
        case .none:
            break
        case .low:
            // Dots
            let step: CGFloat = 5
            var y = bounds.minY + step / 2
            while y < bounds.maxY {
                var x = bounds.minX + step / 2
                while x < bounds.maxX {
                    clipped.fill(Path(ellipseIn: CGRect(x: x - 0.7, y: y - 0.7, width: 1.4, height: 1.4)), with: ink)
                    x += step
                }
                y += step
            }
        case .medium:
            Self.hatch(bounds, step: 5, rising: true, in: clipped, ink: ink)
        case .high:
            Self.hatch(bounds, step: 4, rising: true, in: clipped, ink: ink)
            Self.hatch(bounds, step: 4, rising: false, in: clipped, ink: ink)
        }
    }

    private static func hatch(_ bounds: CGRect, step: CGFloat, rising: Bool, in context: GraphicsContext, ink: GraphicsContext.Shading) {
        var lines = Path()
        let span = bounds.width + bounds.height
        var offset: CGFloat = 0
        while offset < span {
            if rising {
                lines.move(to: CGPoint(x: bounds.minX + offset, y: bounds.maxY))
                lines.addLine(to: CGPoint(x: bounds.minX + offset - bounds.height, y: bounds.minY))
            } else {
                lines.move(to: CGPoint(x: bounds.minX + offset - bounds.height, y: bounds.maxY))
                lines.addLine(to: CGPoint(x: bounds.minX + offset, y: bounds.minY))
            }
            offset += step
        }
        context.stroke(lines, with: ink, lineWidth: 0.8)
    }
}

/// A small legend swatch drawn with the same fill and pattern as the figure.
private struct HeatSwatch: View {
    let level: HeatLevel

    var body: some View {
        Canvas { context, size in
            let path = RoundedRectangle(cornerRadius: 3).path(in: CGRect(origin: .zero, size: size))
            level.draw(path, in: context)
            context.stroke(path, with: .color(.gray.opacity(0.5)), lineWidth: 0.5)
        }
    }
}

// MARK: - Body Front View
struct BodyFrontView: View {
    let muscleVolumes: [MuscleGroup: Double]
    let maxVolume: Double

    private static var viewLabel: String { String(localized: "Front of body") }

    private static let drawnMuscles: [MuscleGroup] = [
        .chest, .shoulders, .biceps, .forearms, .abs, .obliques, .quads, .calves
    ]

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            // Draw body outline
            drawBodyOutline(context: context, size: size)

            // Draw muscle regions with intensity colors
            // Chest
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.28, y: h * 0.18, width: w * 0.44, height: h * 0.12),
                muscle: .chest,
                cornerRadius: 8
            )

            // Shoulders (front delts)
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.15, y: h * 0.16, width: w * 0.12, height: h * 0.08),
                muscle: .shoulders,
                cornerRadius: 6
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.73, y: h * 0.16, width: w * 0.12, height: h * 0.08),
                muscle: .shoulders,
                cornerRadius: 6
            )

            // Biceps
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.08, y: h * 0.26, width: w * 0.10, height: h * 0.12),
                muscle: .biceps,
                cornerRadius: 5
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.82, y: h * 0.26, width: w * 0.10, height: h * 0.12),
                muscle: .biceps,
                cornerRadius: 5
            )

            // Forearms
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.05, y: h * 0.38, width: w * 0.08, height: h * 0.14),
                muscle: .forearms,
                cornerRadius: 4
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.87, y: h * 0.38, width: w * 0.08, height: h * 0.14),
                muscle: .forearms,
                cornerRadius: 4
            )

            // Abs
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.35, y: h * 0.31, width: w * 0.30, height: h * 0.18),
                muscle: .abs,
                cornerRadius: 6
            )

            // Obliques
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.25, y: h * 0.34, width: w * 0.10, height: h * 0.12),
                muscle: .obliques,
                cornerRadius: 4
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.65, y: h * 0.34, width: w * 0.10, height: h * 0.12),
                muscle: .obliques,
                cornerRadius: 4
            )

            // Quads
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.28, y: h * 0.52, width: w * 0.18, height: h * 0.22),
                muscle: .quads,
                cornerRadius: 8
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.54, y: h * 0.52, width: w * 0.18, height: h * 0.22),
                muscle: .quads,
                cornerRadius: 8
            )

            // Calves (front)
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.30, y: h * 0.78, width: w * 0.14, height: h * 0.14),
                muscle: .calves,
                cornerRadius: 6
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.56, y: h * 0.78, width: w * 0.14, height: h * 0.14),
                muscle: .calves,
                cornerRadius: 6
            )
        }
        .accessibilityElement()
        .accessibilityLabel(Self.viewLabel)
        .accessibilityValue(accessibilitySummary)
    }

    private func drawBodyOutline(context: GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height

        var path = Path()

        // Head
        path.addEllipse(in: CGRect(x: w * 0.38, y: h * 0.02, width: w * 0.24, height: h * 0.10))

        // Neck
        path.addRect(CGRect(x: w * 0.43, y: h * 0.11, width: w * 0.14, height: h * 0.04))

        // Torso
        path.addRoundedRect(in: CGRect(x: w * 0.25, y: h * 0.15, width: w * 0.50, height: h * 0.35), cornerSize: CGSize(width: 10, height: 10))

        // Arms
        path.addRoundedRect(in: CGRect(x: w * 0.05, y: h * 0.18, width: w * 0.18, height: h * 0.36), cornerSize: CGSize(width: 8, height: 8))
        path.addRoundedRect(in: CGRect(x: w * 0.77, y: h * 0.18, width: w * 0.18, height: h * 0.36), cornerSize: CGSize(width: 8, height: 8))

        // Legs
        path.addRoundedRect(in: CGRect(x: w * 0.26, y: h * 0.50, width: w * 0.22, height: h * 0.46), cornerSize: CGSize(width: 10, height: 10))
        path.addRoundedRect(in: CGRect(x: w * 0.52, y: h * 0.50, width: w * 0.22, height: h * 0.46), cornerSize: CGSize(width: 10, height: 10))

        context.stroke(path, with: .color(.gray.opacity(0.4)), lineWidth: 1)
    }

    private func drawMuscleRegion(context: GraphicsContext, rect: CGRect, muscle: MuscleGroup, cornerRadius: CGFloat) {
        let path = RoundedRectangle(cornerRadius: cornerRadius).path(in: rect)
        level(for: muscle).draw(path, in: context)
    }

    private func level(for muscle: MuscleGroup) -> HeatLevel {
        guard maxVolume > 0 else { return .none }
        return HeatLevel(intensity: (muscleVolumes[muscle] ?? 0) / maxVolume)
    }


    /// Text equivalent of the figure: every muscle drawn here with its level.
    private var accessibilitySummary: String {
        Self.drawnMuscles
            .map { "\($0.displayName), \(level(for: $0).label)" }
            .joined(separator: "; ")
    }
}

// MARK: - Body Back View
struct BodyBackView: View {
    let muscleVolumes: [MuscleGroup: Double]
    let maxVolume: Double

    private static var viewLabel: String { String(localized: "Back of body") }

    private static let drawnMuscles: [MuscleGroup] = [
        .traps, .back, .lats, .lowerBack, .shoulders, .triceps, .glutes, .hamstrings, .calves
    ]

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            // Draw body outline
            drawBodyOutline(context: context, size: size)

            // Traps
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.32, y: h * 0.12, width: w * 0.36, height: h * 0.08),
                muscle: .traps,
                cornerRadius: 6
            )

            // Back (upper)
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.28, y: h * 0.20, width: w * 0.44, height: h * 0.14),
                muscle: .back,
                cornerRadius: 8
            )

            // Lats
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.24, y: h * 0.28, width: w * 0.14, height: h * 0.14),
                muscle: .lats,
                cornerRadius: 6
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.62, y: h * 0.28, width: w * 0.14, height: h * 0.14),
                muscle: .lats,
                cornerRadius: 6
            )

            // Lower back
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.35, y: h * 0.38, width: w * 0.30, height: h * 0.10),
                muscle: .lowerBack,
                cornerRadius: 6
            )

            // Rear delts
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.15, y: h * 0.16, width: w * 0.12, height: h * 0.08),
                muscle: .shoulders,
                cornerRadius: 6
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.73, y: h * 0.16, width: w * 0.12, height: h * 0.08),
                muscle: .shoulders,
                cornerRadius: 6
            )

            // Triceps
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.08, y: h * 0.26, width: w * 0.10, height: h * 0.12),
                muscle: .triceps,
                cornerRadius: 5
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.82, y: h * 0.26, width: w * 0.10, height: h * 0.12),
                muscle: .triceps,
                cornerRadius: 5
            )

            // Glutes
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.28, y: h * 0.48, width: w * 0.20, height: h * 0.10),
                muscle: .glutes,
                cornerRadius: 8
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.52, y: h * 0.48, width: w * 0.20, height: h * 0.10),
                muscle: .glutes,
                cornerRadius: 8
            )

            // Hamstrings
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.28, y: h * 0.58, width: w * 0.18, height: h * 0.18),
                muscle: .hamstrings,
                cornerRadius: 8
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.54, y: h * 0.58, width: w * 0.18, height: h * 0.18),
                muscle: .hamstrings,
                cornerRadius: 8
            )

            // Calves (back)
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.30, y: h * 0.78, width: w * 0.14, height: h * 0.14),
                muscle: .calves,
                cornerRadius: 6
            )
            drawMuscleRegion(
                context: context,
                rect: CGRect(x: w * 0.56, y: h * 0.78, width: w * 0.14, height: h * 0.14),
                muscle: .calves,
                cornerRadius: 6
            )
        }
        .accessibilityElement()
        .accessibilityLabel(Self.viewLabel)
        .accessibilityValue(accessibilitySummary)
    }

    private func drawBodyOutline(context: GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height

        var path = Path()

        // Head
        path.addEllipse(in: CGRect(x: w * 0.38, y: h * 0.02, width: w * 0.24, height: h * 0.10))

        // Neck
        path.addRect(CGRect(x: w * 0.43, y: h * 0.11, width: w * 0.14, height: h * 0.04))

        // Torso
        path.addRoundedRect(in: CGRect(x: w * 0.25, y: h * 0.15, width: w * 0.50, height: h * 0.35), cornerSize: CGSize(width: 10, height: 10))

        // Arms
        path.addRoundedRect(in: CGRect(x: w * 0.05, y: h * 0.18, width: w * 0.18, height: h * 0.36), cornerSize: CGSize(width: 8, height: 8))
        path.addRoundedRect(in: CGRect(x: w * 0.77, y: h * 0.18, width: w * 0.18, height: h * 0.36), cornerSize: CGSize(width: 8, height: 8))

        // Legs
        path.addRoundedRect(in: CGRect(x: w * 0.26, y: h * 0.50, width: w * 0.22, height: h * 0.46), cornerSize: CGSize(width: 10, height: 10))
        path.addRoundedRect(in: CGRect(x: w * 0.52, y: h * 0.50, width: w * 0.22, height: h * 0.46), cornerSize: CGSize(width: 10, height: 10))

        context.stroke(path, with: .color(.gray.opacity(0.4)), lineWidth: 1)
    }

    private func drawMuscleRegion(context: GraphicsContext, rect: CGRect, muscle: MuscleGroup, cornerRadius: CGFloat) {
        let path = RoundedRectangle(cornerRadius: cornerRadius).path(in: rect)
        level(for: muscle).draw(path, in: context)
    }

    private func level(for muscle: MuscleGroup) -> HeatLevel {
        guard maxVolume > 0 else { return .none }
        return HeatLevel(intensity: (muscleVolumes[muscle] ?? 0) / maxVolume)
    }


    /// Text equivalent of the figure: every muscle drawn here with its level.
    private var accessibilitySummary: String {
        Self.drawnMuscles
            .map { "\($0.displayName), \(level(for: $0).label)" }
            .joined(separator: "; ")
    }
}
#endif
