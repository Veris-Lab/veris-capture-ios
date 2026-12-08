import UIKit

/// Port of Android `FaceOverlayView.kt`.
///
/// Opaque fill (white by default) with an oval cut-out centred in the view
/// (rx = 0.33 × width, ry = 1.28 × rx), a soft-white rim, ONE green progress arc that sweeps
/// clockwise from 12 o'clock, a success flash ring, the head-turn direction dot + chevron, and
/// the SANDBOX badge.
///
/// Android draws in physical pixels; every Android pixel constant here is divided by the
/// screen scale (`px(_:)`) so the iOS rendering matches physically on a 3× phone.
final class FaceOverlayView: UIView {

    enum OvalState { case idle, guidance, detected, stabilizing, success }

    /// Direction the user should move toward (Android `DotTarget`).
    enum DotTarget { case left, right, top, bottom }

    // MARK: - Public API

    /// Oval cut-out in this view's coordinate space. Valid after layout.
    private(set) var ovalRect: CGRect = .zero

    /// Called whenever the oval rect changes (layout / rotation). The orchestrator maps it into
    /// frame coordinates (centring check, flash sampling) and repositions the pill.
    var onOvalRectChanged: ((CGRect) -> Void)?

    /// Oval in another view's coordinates (e.g. the window, for the flash cut-out).
    func ovalRect(in other: UIView?) -> CGRect { convert(ovalRect, to: other) }

    /// Fill outside the oval. Android uses solid white regardless of theme.
    var backgroundFillColor: UIColor = .white { didSet { setNeedsDisplay() } }

    /// Shows the "SANDBOX" badge (top-right) when true.
    var isSandboxMode = false { didSet { setNeedsDisplay() } }

    func applyTheme(_ theme: VerisTheme, enabled: Bool) {
        guard enabled else { return }
        detectedColor = theme.primaryColor
        stabilizingColor = theme.primaryColor
        successColor = theme.successColor
        setNeedsDisplay()
    }

    func setState(_ newState: OvalState, progress newProgress: CGFloat = 0) {
        guard state != newState || progress != newProgress else { return }
        state = newState; progress = newProgress
        setNeedsDisplay()
    }

    /// Session-cumulative challenge progress 0–1 (drives the green arc during liveness).
    func setArcScore(_ score: CGFloat) {
        let c = min(max(score, 0), 1)
        guard c != arcScore else { return }
        arcScore = c; setNeedsDisplay()
    }

    func setDotHoldProgress(_ value: CGFloat) {
        let c = min(max(value, 0), 1)
        guard c != dotHoldProgress else { return }
        dotHoldProgress = c; setNeedsDisplay()
    }

    /// Show / hide the pulsing direction dot (nil hides it and resets the arc, as Android).
    func setDotTarget(_ target: DotTarget?) {
        guard dotTarget != target else { return }
        dotTarget = target
        if target != nil { startPulse() } else { stopPulse(); pulse = 0; arcScore = 0 }
        setNeedsDisplay()
    }

    /// One-shot green ring burst (750 ms, decelerate) — call when all challenges pass.
    func triggerSuccessFlash() {
        flashStart = CACurrentMediaTime()
        flashValue = 1
        ensureDisplayLink()
    }

    // MARK: - State

    private var state: OvalState = .idle
    private var progress: CGFloat = 0
    private var arcScore: CGFloat = 0
    private var dotHoldProgress: CGFloat = 0
    private var dotTarget: DotTarget?
    private var pulse: CGFloat = 0
    private var pulseStart: CFTimeInterval?
    private var flashStart: CFTimeInterval?
    private var flashValue: CGFloat = 0   // 1 → 0
    private var displayLink: CADisplayLink?

    private var detectedColor = UIColor(verisHex: 0x2563EB)
    private var stabilizingColor = UIColor(verisHex: 0x4ADE80)
    private var successColor = UIColor(verisHex: 0x16A34A)
    private let flashColor = UIColor(verisHex: 0x22C55E)
    private let dotColor = UIColor(verisHex: 0x16A34A)
    private let rimColor = UIColor(white: 1, alpha: CGFloat(0xE6) / 255)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var scale: CGFloat { max(window?.screen.scale ?? traitCollection.displayScale, 1) }
    private func px(_ v: CGFloat) -> CGFloat { v / scale }
    private var dotRadius: CGFloat { min(max(bounds.width * 0.065, px(40)), px(72)) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, h = bounds.height
        // Sized from the SHORT side: identical to the original `w * 0.33` in portrait (phones are
        // locked there), and keeps the oval inside the view — at the same on-screen size, i.e. the
        // same face-to-frame scale — on a landscape-held iPad / Mac window.
        let rx = min(w, h) * 0.33
        let ry = rx * 1.28
        let r = CGRect(x: w / 2 - rx, y: h / 2 - ry, width: rx * 2, height: ry * 2)
        if r != ovalRect {
            ovalRect = r
            setNeedsDisplay()
            onOvalRectChanged?(r)
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { displayLink?.invalidate(); displayLink = nil }
        else if dotTarget != nil || flashValue > 0 { ensureDisplayLink() }
    }

    // MARK: - Animation

    private func startPulse() { pulseStart = CACurrentMediaTime(); ensureDisplayLink() }
    private func stopPulse() { pulseStart = nil }

    private func ensureDisplayLink() {
        guard displayLink == nil, window != nil else { return }
        let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.tick))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    fileprivate func tick() {
        let now = CACurrentMediaTime()
        var active = false
        if let s = pulseStart {
            // 900 ms restart, accelerate-decelerate
            let t = CGFloat((now - s).truncatingRemainder(dividingBy: 0.9) / 0.9)
            pulse = (1 - cos(.pi * t)) / 2
            active = true
        }
        if let s = flashStart {
            let t = CGFloat(min((now - s) / 0.75, 1))
            flashValue = 1 - (1 - (1 - t) * (1 - t))   // DecelerateInterpolator on 1→0
            if t >= 1 { flashStart = nil; flashValue = 0 } else { active = true }
        }
        setNeedsDisplay()
        if !active { displayLink?.invalidate(); displayLink = nil }
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), ovalRect.width > 0 else { return }

        // Background with oval cut-out
        let bg = UIBezierPath(rect: bounds)
        bg.append(UIBezierPath(ovalIn: ovalRect))
        bg.usesEvenOddFillRule = true
        backgroundFillColor.setFill()
        bg.fill()

        if isSandboxMode { drawSandboxBadge() }

        // Success flash ring
        if flashValue > 0 {
            ctx.saveGState()
            ctx.setStrokeColor(flashColor.withAlphaComponent(flashValue).cgColor)
            ctx.setLineWidth(px(14 + 28 * flashValue))
            ctx.strokeEllipse(in: ovalRect)
            ctx.restoreGState()
        }

        // Rim: soft white, success colour on SUCCESS
        ctx.setStrokeColor((state == .success ? successColor : rimColor).cgColor)
        ctx.setLineWidth(px(18))
        ctx.strokeEllipse(in: ovalRect)

        // Green sweep from 12 o'clock
        let sweep: CGFloat
        if state != .success && arcScore > 0 { sweep = arcScore }
        else if state == .stabilizing && progress > 0 { sweep = progress }
        else { sweep = 0 }
        if sweep > 0 {
            let arc = ovalArc(fraction: sweep)
            ctx.saveGState()
            ctx.addPath(arc)
            ctx.setStrokeColor(successColor.cgColor)
            ctx.setLineWidth(px(22))
            ctx.setLineCap(.round)
            ctx.strokePath()
            ctx.restoreGState()
        }

        if let target = dotTarget { drawDot(ctx, target) }
    }

    /// Clockwise arc along the oval starting at 12 o'clock, `fraction` of a full turn
    /// (Android `drawArc(oval, -90, sweep*360)` — angles are parametric on the ellipse).
    private func ovalArc(fraction: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let cx = ovalRect.midX, cy = ovalRect.midY
        let rx = ovalRect.width / 2, ry = ovalRect.height / 2
        // Android sweeps in "ellipse angle" space; build via a scaled circle arc.
        let t = CGAffineTransform(translationX: cx, y: cy).scaledBy(x: rx, y: ry)
        path.addArc(center: .zero, radius: 1, startAngle: -.pi / 2,
                    endAngle: -.pi / 2 + 2 * .pi * fraction, clockwise: false, transform: t)
        return path
    }

    private func drawSandboxBadge() {
        let font = UIFont.monospacedSystemFont(ofSize: px(28), weight: .bold)
        let label = "SANDBOX" as NSString
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(verisHex: 0xFDE68A)]
        let size = label.size(withAttributes: attrs)
        let padH = px(16), padV = px(10), margin = px(20)
        let badge = CGRect(x: bounds.width - size.width - padH * 2 - margin, y: margin + safeAreaInsets.top,
                           width: size.width + padH * 2, height: px(28) + padV * 2)
        UIColor(red: 0x92 / 255, green: 0x40 / 255, blue: 0x0E / 255, alpha: CGFloat(0xCC) / 255).setFill()
        UIBezierPath(roundedRect: badge, cornerRadius: px(8)).fill()
        label.draw(at: CGPoint(x: badge.midX - size.width / 2, y: badge.midY - size.height / 2), withAttributes: attrs)
    }

    private func dotPosition(_ target: DotTarget) -> CGPoint {
        let r = dotRadius, margin = r * 1.8
        switch target {
        case .left:   return CGPoint(x: max(ovalRect.minX - margin, r + px(8)), y: ovalRect.midY)
        case .right:  return CGPoint(x: min(ovalRect.maxX + margin, bounds.width - r - px(8)), y: ovalRect.midY)
        case .top:    return CGPoint(x: ovalRect.midX, y: max(ovalRect.minY - margin, r + px(8)))
        case .bottom: return CGPoint(x: ovalRect.midX, y: min(ovalRect.maxY + margin, bounds.height - r - px(8)))
        }
    }

    private func drawDot(_ ctx: CGContext, _ target: DotTarget) {
        let p = dotPosition(target), r = dotRadius
        func circle(_ radius: CGFloat) -> CGRect { CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2) }
        ctx.saveGState()
        ctx.setLineWidth(px(5))
        // Pulsing outer ring
        ctx.setStrokeColor(dotColor.withAlphaComponent(max(0, min(200, (1 - pulse) * 200)) / 255).cgColor)
        ctx.strokeEllipse(in: circle(r + pulse * r * 1.6))
        // Inner ring
        ctx.setStrokeColor(dotColor.withAlphaComponent(max(0, min(100, (1 - pulse) * 100)) / 255).cgColor)
        ctx.strokeEllipse(in: circle(r * 1.25))
        // Solid dot
        ctx.setFillColor(dotColor.cgColor)
        ctx.fillEllipse(in: circle(r))
        // Hold-progress arc
        if dotHoldProgress > 0 {
            let w = px(7)
            ctx.setStrokeColor(flashColor.cgColor)
            ctx.setLineWidth(w); ctx.setLineCap(.round)
            ctx.addArc(center: p, radius: r + w * 1.4, startAngle: -.pi / 2,
                       endAngle: -.pi / 2 + 2 * .pi * dotHoldProgress, clockwise: false)
            ctx.strokePath()
        }
        // White centre
        ctx.setFillColor(UIColor(white: 1, alpha: 220 / 255).cgColor)
        ctx.fillEllipse(in: circle(r * 0.35))
        // Chevron on the oval edge
        let s = r * 0.55, cx = ovalRect.midX, cy = ovalRect.midY
        let tri = CGMutablePath()
        switch target {
        case .left:
            tri.move(to: CGPoint(x: ovalRect.minX - s * 1.2, y: cy))
            tri.addLine(to: CGPoint(x: ovalRect.minX + s * 0.3, y: cy - s)); tri.addLine(to: CGPoint(x: ovalRect.minX + s * 0.3, y: cy + s))
        case .right:
            tri.move(to: CGPoint(x: ovalRect.maxX + s * 1.2, y: cy))
            tri.addLine(to: CGPoint(x: ovalRect.maxX - s * 0.3, y: cy - s)); tri.addLine(to: CGPoint(x: ovalRect.maxX - s * 0.3, y: cy + s))
        case .top:
            tri.move(to: CGPoint(x: cx, y: ovalRect.minY - s * 1.2))
            tri.addLine(to: CGPoint(x: cx - s, y: ovalRect.minY + s * 0.3)); tri.addLine(to: CGPoint(x: cx + s, y: ovalRect.minY + s * 0.3))
        case .bottom:
            tri.move(to: CGPoint(x: cx, y: ovalRect.maxY + s * 1.2))
            tri.addLine(to: CGPoint(x: cx - s, y: ovalRect.maxY - s * 0.3)); tri.addLine(to: CGPoint(x: cx + s, y: ovalRect.maxY - s * 0.3))
        }
        tri.closeSubpath()
        ctx.addPath(tri)
        ctx.setFillColor(UIColor(white: 1, alpha: 200 / 255).cgColor)
        ctx.fillPath()
        ctx.restoreGState()
    }
}

/// Weak trampoline so CADisplayLink does not retain the view.
private final class DisplayLinkProxy {
    weak var view: FaceOverlayView?
    init(_ v: FaceOverlayView) { view = v }
    @objc func tick() { view?.tick() }
}
