import UIKit

/// Port of FaceCaptureActivity performHaptic(level) (FCA:4765) plus its call-site rules:
///  • tick  (level 1, EFFECT_TICK)  — first quality pass; challenge score reaching 0.85
///    (re-armed once it falls below 0.65),
///  • click (level 2, EFFECT_CLICK) — challenge sequence passed; final success.
/// All calls are no-ops when `enabled` is false (VerisConfig.hapticEnabled). Main thread.
final class Haptics {
    var enabled: Bool
    private let tickGen = UIImpactFeedbackGenerator(style: .light)
    private let clickGen = UIImpactFeedbackGenerator(style: .medium)
    private var firstQualityFired = false
    private var peakFired = false

    init(enabled: Bool) {
        self.enabled = enabled
        if enabled { tickGen.prepare(); clickGen.prepare() }
    }

    func tick() {
        guard enabled else { return }
        tickGen.impactOccurred()
        tickGen.prepare()
    }

    func click() {
        guard enabled else { return }
        clickGen.impactOccurred()
        clickGen.prepare()
    }

    /// First frame that passes the quality gate in a session (fires once).
    func qualityPassed() {
        guard !firstQualityFired else { return }
        firstQualityFired = true
        tick()
    }

    /// Per-frame active-challenge score: tick at ≥ 0.85, re-arm below 0.65.
    func challengeScore(_ score: Float) {
        if score >= 0.85 && !peakFired { peakFired = true; tick() }
        else if score < 0.65 { peakFired = false }
    }

    /// A challenge completed / sequence restarted — re-arm the 85 % tick.
    func resetChallengePeak() { peakFired = false }

    /// Challenge sequence passed (before the "Done" pill).
    func challengesPassed() { click() }

    /// Final success.
    func success() { click() }

    /// New session only. Android does NOT re-arm the first-quality tick on an environment
    /// retry or face-lost soft restart, so don't call this there.
    func resetSession() { firstQualityFired = false; peakFired = false }
}
