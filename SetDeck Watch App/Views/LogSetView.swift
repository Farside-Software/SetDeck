//
//  LogSetView.swift
//  SetDeck Watch App
//
//  Created by Nick Molargik on 1/9/26.
//
//  Simple view for logging a completed set.
//

import SwiftUI
import SetDeckCore

struct LogSetView: View {
    let set: WatchSet
    let exerciseId: UUID
    let exerciseName: String

    @Environment(\.dismiss) private var dismiss
    @Environment(WatchWorkoutSession.self) private var session

    @State private var reps: Int
    @State private var weight: Int

    init(set: WatchSet, exerciseId: UUID, exerciseName: String) {
        self.set = set
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self._reps = State(initialValue: set.targetReps ?? 10)
        self._weight = State(initialValue: Int(set.weight ?? 0))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Title
                Text("Log Set")
                    .font(.headline)
                    .foregroundStyle(.white)

                // Reps control
                StepperCard(
                    caption: "REPS",
                    name: "Reps",
                    decreaseLabel: "Decrease reps",
                    increaseLabel: "Increase reps",
                    valueSuffix: "",
                    value: $reps,
                    step: 1,
                    range: 1...99
                )

                // Weight control
                StepperCard(
                    caption: "WEIGHT (\(set.weightUnit.uppercased()))",
                    name: "Weight",
                    decreaseLabel: "Decrease weight",
                    increaseLabel: "Increase weight",
                    valueSuffix: " \(set.weightUnit)",
                    value: $weight,
                    step: 5,
                    range: 0...1000
                )

                // Log button
                Button(action: saveSet) {
                    Text("Log")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.green)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)

                // Cancel button
                Button {
                    dismiss()
                } label: {
                    Text("Cancel")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
    }

    private func saveSet() {
        session.log(set: set, exerciseId: exerciseId, reps: reps, weight: Double(weight))
        dismiss()
    }
}

/// A labelled minus / value / plus control. VoiceOver reads the name and value and can adjust it
/// with swipes; the two buttons keep their own names so Voice Control can say "Increase Reps".
private struct StepperCard: View {
    let caption: LocalizedStringKey
    let name: LocalizedStringKey
    let decreaseLabel: LocalizedStringKey
    let increaseLabel: LocalizedStringKey
    let valueSuffix: String
    @Binding var value: Int
    let step: Int
    let range: ClosedRange<Int>

    var body: some View {
        VStack(spacing: 4) {
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.gray)
                .accessibilityHidden(true)

            HStack {
                Button {
                    decrement()
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(decreaseLabel)

                Text("\(value)")
                    .font(.title.bold())
                    .foregroundStyle(.white)
                    .frame(minWidth: 50)
                    .accessibilityLabel(name)
                    .accessibilityValue("\(value)\(valueSuffix)")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: increment()
                        case .decrement: decrement()
                        @unknown default: break
                        }
                    }

                Button {
                    increment()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(increaseLabel)
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.1))
        .cornerRadius(10)
    }

    private func decrement() {
        if value - step >= range.lowerBound { value -= step }
        WatchHaptics.selectionChanged()
    }

    private func increment() {
        if value + step <= range.upperBound { value += step }
        WatchHaptics.selectionChanged()
    }
}

#Preview {
    LogSetView(
        set: WatchRoutine.sample.exercises[0].sets[0],
        exerciseId: UUID(),
        exerciseName: "Bench Press"
    )
    .environment(WatchWorkoutSession.shared)
}
