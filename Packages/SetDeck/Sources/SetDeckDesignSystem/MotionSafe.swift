//
//  MotionSafe.swift
//  SetDeckDesignSystem
//
//  One shared place for Reduce Motion. Everything that springs, slides, scales, loops or
//  spins goes through these helpers, so the system "Reduce Motion" setting
//  (`accessibilityReduceMotion`) is honoured the same way on every screen.
//
//  - Views read the setting from the environment through the modifiers below.
//  - Imperative code (`withAnimation` call sites) uses `withMotionSafeAnimation`, which
//    reads the same system switch directly.
//  - Reduced motion never removes information: state still changes, it just changes
//    without movement. Appear/disappear transitions fall back to a plain fade.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Current setting

public enum MotionSafe {
    /// The system Reduce Motion setting, for code that has no `Environment` to read.
    public static var isReduced: Bool {
        #if canImport(UIKit) && !os(watchOS)
        UIAccessibility.isReduceMotionEnabled
        #else
        false
        #endif
    }
}

extension MotionSafe {
    /// `full` normally; `reduced` (a quiet fade, or none) when Reduce Motion is on.
    public static func animation(_ full: Animation, reduced: Animation? = nil) -> Animation? {
        isReduced ? reduced : full
    }
}

/// Drop-in for `withAnimation`: runs the change with no animation when Reduce Motion is on.
@discardableResult
public func withMotionSafeAnimation<Result>(
    _ animation: Animation? = .default,
    _ body: () throws -> Result
) rethrows -> Result {
    try withAnimation(MotionSafe.isReduced ? nil : animation, body)
}

// MARK: - Modifiers

private struct MotionSafeAnimationModifier<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let value: Value

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

private struct MotionSafeTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let transition: AnyTransition

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : transition)
    }
}

private struct MotionSafeSymbolEffectsModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.symbolEffectsRemoved(reduceMotion)
    }
}

private struct MotionSafeContentTransitionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let transition: ContentTransition

    func body(content: Content) -> some View {
        content.contentTransition(reduceMotion ? .identity : transition)
    }
}

extension View {
    /// `.animation(_:value:)` that does nothing under Reduce Motion.
    public func motionSafeAnimation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(MotionSafeAnimationModifier(animation: animation, value: value))
    }

    /// `.transition(_:)` that becomes a plain fade under Reduce Motion.
    public func motionSafeTransition(_ transition: AnyTransition) -> some View {
        modifier(MotionSafeTransitionModifier(transition: transition))
    }

    /// Turns SF Symbol effects (pulse, bounce, …) off under Reduce Motion.
    public func motionSafeSymbolEffects() -> some View {
        modifier(MotionSafeSymbolEffectsModifier())
    }

    /// `.contentTransition(_:)` that skips the rolling digits under Reduce Motion.
    public func motionSafeContentTransition(_ transition: ContentTransition) -> some View {
        modifier(MotionSafeContentTransitionModifier(transition: transition))
    }
}
