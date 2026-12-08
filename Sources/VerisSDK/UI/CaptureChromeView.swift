import UIKit

/// Delegate for the on-camera controls.
protocol CaptureChromeViewDelegate: AnyObject {
    /// Close (chevron) tapped — the orchestrator finishes with `.cancelled`.
    func captureChromeDidTapClose(_ chrome: CaptureChromeView)
    /// Mute toggled. `voiceEnabled` is the new state; the orchestrator forwards it to
    /// `VoiceGuide.setMuted(!voiceEnabled)` and `InstructionPresenter.voiceEnabled`.
    func captureChrome(_ chrome: CaptureChromeView, didToggleVoice voiceEnabled: Bool)
}

/// Challenge icons shown inside the pill (Android ic_challenge_*).
enum ChallengeIconKind { case blink, headTurn, nod }

/// All capture-screen chrome from Android `activity_veris_capture.xml` + FaceCaptureActivity:
/// instruction pill (sits on the oval top), pulsing challenge icon, close chip, mute chip,
/// "Powered by Veris •" branding row, lighting coach chip and the "Done" pill pop.
///
/// Add it full-screen above `FaceOverlayView` and call ``positionPill(ovalRect:)`` with the
/// overlay's oval (in this view's coordinates) whenever it changes. Transparent to touches
/// outside its controls.
final class CaptureChromeView: UIView {

    weak var delegate: CaptureChromeViewDelegate?

    // MARK: Subviews
    let pill = UIView()
    let instructionLabel = UILabel()
    let challengeIcon = UIImageView()
    let closeButton = UIButton(type: .custom)
    let muteButton = UIButton(type: .custom)
    let brandingRow = UIStackView()
    private let poweredLabel = UILabel()
    private let wordmarkLabel = UILabel()
    private let brandDot = UIView()
    private let separatorLabel = UILabel()
    private let clientLabel = UILabel()
    private let coachChip = PaddedLabel()
    private let pillStack = UIStackView()

    private var pillTop: NSLayoutConstraint!
    private var pillBackground = UIColor(verisHex: 0x17191C)
    private var pillTextColor = UIColor.white
    private(set) var currentInstruction = ""
    private(set) var voiceEnabled = true

    static let brandTeal = UIColor(verisHex: 0x4FB6A3)
    static let controlTint = UIColor(verisHex: 0x5F6368)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        build()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let v = super.hitTest(point, with: event)
        return v === self ? nil : v
    }

    // MARK: - Build

    private func build() {
        // Instruction pill — CardView r24, #17191C, elevation 4, padding 12/20/22.
        pill.translatesAutoresizingMaskIntoConstraints = false
        pill.backgroundColor = pillBackground
        pill.layer.cornerRadius = 24
        pill.layer.shadowColor = UIColor.black.cgColor
        pill.layer.shadowOpacity = 0.18
        pill.layer.shadowRadius = 4
        pill.layer.shadowOffset = CGSize(width: 0, height: 2)
        addSubview(pill)

        pillStack.translatesAutoresizingMaskIntoConstraints = false
        pillStack.axis = .horizontal
        pillStack.alignment = .center
        pillStack.spacing = 10
        pill.addSubview(pillStack)

        challengeIcon.translatesAutoresizingMaskIntoConstraints = false
        challengeIcon.tintColor = .white
        challengeIcon.contentMode = .scaleAspectFit
        challengeIcon.isHidden = true
        challengeIcon.isAccessibilityElement = false
        NSLayoutConstraint.activate([challengeIcon.widthAnchor.constraint(equalToConstant: 20),
                                     challengeIcon.heightAnchor.constraint(equalToConstant: 20)])

        instructionLabel.font = .systemFont(ofSize: 18, weight: .bold)
        instructionLabel.textColor = pillTextColor
        instructionLabel.numberOfLines = 1
        instructionLabel.lineBreakMode = .byTruncatingTail
        instructionLabel.text = "Position your face in the oval"
        instructionLabel.accessibilityTraits = .updatesFrequently
        instructionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        pillStack.addArrangedSubview(challengeIcon)
        pillStack.addArrangedSubview(instructionLabel)

        pillTop = pill.topAnchor.constraint(equalTo: topAnchor, constant: 16)
        NSLayoutConstraint.activate([
            pillTop,
            pill.centerXAnchor.constraint(equalTo: centerXAnchor),
            pill.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            pillStack.topAnchor.constraint(equalTo: pill.topAnchor, constant: 12),
            pillStack.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -12),
            pillStack.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 20),
            pillStack.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -22),
            instructionLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 280),
        ])

        // Close — 40pt light chip (#F5F5F7), chevron tinted #5F6368, top-left.
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.backgroundColor = UIColor(verisHex: 0xF5F5F7)
        closeButton.layer.cornerRadius = 20
        closeButton.setImage(VerisIcon.chevronLeft.image(size: 24), for: .normal)
        closeButton.tintColor = Self.controlTint
        closeButton.accessibilityLabel = "Close verification"
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        addSubview(closeButton)

        // Mute — 48pt white chip, elevation 2, bottom-left.
        muteButton.translatesAutoresizingMaskIntoConstraints = false
        muteButton.backgroundColor = .white
        muteButton.layer.cornerRadius = 24
        muteButton.layer.shadowColor = UIColor.black.cgColor
        muteButton.layer.shadowOpacity = 0.12
        muteButton.layer.shadowRadius = 2
        muteButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        muteButton.tintColor = Self.controlTint
        muteButton.accessibilityLabel = "Toggle voice"
        muteButton.addTarget(self, action: #selector(muteTapped), for: .touchUpInside)
        addSubview(muteButton)
        updateMuteIcon()

        NSLayoutConstraint.activate([
            closeButton.widthAnchor.constraint(equalToConstant: 40),
            closeButton.heightAnchor.constraint(equalToConstant: 40),
            closeButton.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 16),
            closeButton.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 4),
            muteButton.widthAnchor.constraint(equalToConstant: 48),
            muteButton.heightAnchor.constraint(equalToConstant: 48),
            muteButton.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 20),
            muteButton.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -16),
        ])

        // Branding row — bottom centre, 48pt tall.
        brandingRow.translatesAutoresizingMaskIntoConstraints = false
        brandingRow.axis = .horizontal
        brandingRow.alignment = .center
        brandingRow.isUserInteractionEnabled = false
        addSubview(brandingRow)
        poweredLabel.text = "Powered by "
        poweredLabel.font = .systemFont(ofSize: 12)
        poweredLabel.textColor = UIColor(verisHex: 0x9E9E9E)
        wordmarkLabel.attributedText = NSAttributedString(string: "Veris", attributes: [
            .font: VerisUIResources.wordmarkFont(size: 15),
            .foregroundColor: Self.brandTeal,
            .kern: 15 * 0.04,
        ])
        brandDot.translatesAutoresizingMaskIntoConstraints = false
        brandDot.backgroundColor = Self.brandTeal
        brandDot.layer.cornerRadius = 3
        let dotHolder = UIView()
        dotHolder.translatesAutoresizingMaskIntoConstraints = false
        dotHolder.addSubview(brandDot)
        NSLayoutConstraint.activate([
            dotHolder.widthAnchor.constraint(equalToConstant: 9),
            dotHolder.heightAnchor.constraint(equalToConstant: 10),
            brandDot.widthAnchor.constraint(equalToConstant: 6),
            brandDot.heightAnchor.constraint(equalToConstant: 6),
            brandDot.trailingAnchor.constraint(equalTo: dotHolder.trailingAnchor),
            brandDot.centerYAnchor.constraint(equalTo: dotHolder.centerYAnchor, constant: 2),
        ])
        separatorLabel.text = "  ×  "
        separatorLabel.font = .systemFont(ofSize: 12)
        separatorLabel.textColor = UIColor(verisHex: 0x9E9E9E)
        clientLabel.font = VerisUIResources.clientFont(size: 15, bold: true)
        for v in [poweredLabel, wordmarkLabel, dotHolder, separatorLabel, clientLabel] { brandingRow.addArrangedSubview(v) }
        NSLayoutConstraint.activate([
            brandingRow.heightAnchor.constraint(equalToConstant: 48),
            brandingRow.centerXAnchor.constraint(equalTo: centerXAnchor),
            brandingRow.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
        configureBranding(tier: .verisOnly, clientName: nil)

        // Coach chip — amber capsule, 64pt from top, hidden until needed.
        coachChip.translatesAutoresizingMaskIntoConstraints = false
        coachChip.font = .systemFont(ofSize: 13, weight: .medium)
        coachChip.textColor = UIColor(verisHex: 0x633806)
        coachChip.layer.backgroundColor = UIColor(verisHex: 0xFAEEDA).cgColor  // layer bg honours cornerRadius without masking (keeps the shadow)
        coachChip.insets = UIEdgeInsets(top: 7, left: 14, bottom: 7, right: 14)
        coachChip.layer.masksToBounds = false
        coachChip.layer.shadowColor = UIColor.black.cgColor
        coachChip.layer.shadowOpacity = 0.15
        coachChip.layer.shadowRadius = 8
        coachChip.layer.shadowOffset = CGSize(width: 0, height: 3)
        coachChip.alpha = 0
        coachChip.isHidden = true
        coachChip.isUserInteractionEnabled = true
        coachChip.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(coachChipTapped)))
        addSubview(coachChip)
        NSLayoutConstraint.activate([
            coachChip.centerXAnchor.constraint(equalTo: centerXAnchor),
            coachChip.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 40),
        ])
    }

    @objc private func closeTapped() { delegate?.captureChromeDidTapClose(self) }

    /// Tap on the coach chip (only acted on while it carries an action, e.g. "open camera effects").
    var onCoachChipTap: (() -> Void)?
    @objc private func coachChipTapped() { onCoachChipTap?() }

    @objc private func muteTapped() {
        voiceEnabled.toggle()
        updateMuteIcon()
        delegate?.captureChrome(self, didToggleVoice: voiceEnabled)
    }

    private func updateMuteIcon() {
        muteButton.setImage((voiceEnabled ? VerisIcon.volumeUp : VerisIcon.volumeOff).image(size: 24), for: .normal)
        muteButton.accessibilityValue = voiceEnabled ? "On" : "Off"
    }

    // MARK: - Public API

    /// Initial voice state (hides nothing; just sets the icon). Does not call the delegate.
    func setVoiceEnabled(_ enabled: Bool) { voiceEnabled = enabled; updateMuteIcon() }

    /// Theme: pill colours and instruction font (only when the plan grants UI customisation).
    func applyTheme(_ theme: VerisTheme, customizationEnabled: Bool) {
        let t = customizationEnabled ? theme : VerisTheme()
        pillBackground = t.pillBackground
        pillTextColor = t.pillTextColor
        pill.backgroundColor = pillBackground
        instructionLabel.textColor = pillTextColor
        if customizationEnabled, let name = theme.fontFamily, let f = UIFont(name: name, size: 18) {
            instructionLabel.font = f
        }
    }

    /// Sit the pill directly on the oval arc: its bottom edge 8pt below the oval top
    /// (Android: topMargin = oval.top − pill.height + 8dp). `ovalRect` in this view's coords.
    func positionPill(ovalRect: CGRect) {
        layoutIfNeeded()
        let h = pill.bounds.height > 0 ? pill.bounds.height : pill.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
        pillTop.constant = max(ovalRect.minY - h + 8, safeAreaInsets.top)
        setNeedsLayout()
    }

    /// Cross-fade the pill text (75 ms out / 75 ms in). `completion` runs once visible.
    func setInstruction(_ text: String, completion: (() -> Void)? = nil) {
        guard text != currentInstruction else { completion?(); return }
        currentInstruction = text
        UIView.animate(withDuration: 0.075, animations: { self.instructionLabel.alpha = 0 }) { _ in
            self.instructionLabel.text = text
            UIView.animate(withDuration: 0.075, animations: { self.instructionLabel.alpha = 1 }) { _ in completion?() }
        }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    /// Hide the pill (flash challenge: it would show as a block over the oval top).
    func setPillHidden(_ hidden: Bool) { pill.alpha = hidden ? 0 : 1 }

    // Challenge icon -----------------------------------------------------------------------

    private var shownIcon: ChallengeIconKind?

    /// Show the per-challenge icon with an infinite 1 → 1.18 → 1 pulse (950 ms). nil hides it.
    func showChallengeIcon(_ kind: ChallengeIconKind?) {
        guard let kind else { hideChallengeIcon(); return }
        guard kind != shownIcon else { return }
        shownIcon = kind
        let icon: VerisIcon
        switch kind {
        case .blink: icon = .challengeBlink
        case .headTurn: icon = .challengeHeadTurn
        case .nod: icon = .challengeNod
        }
        challengeIcon.image = icon.image(size: 20)
        challengeIcon.tintColor = pillTextColor
        challengeIcon.isHidden = false
        challengeIcon.layer.removeAnimation(forKey: "pulse")
        let a = CAKeyframeAnimation(keyPath: "transform.scale")
        a.values = [1, 1.18, 1]
        a.keyTimes = [0, 0.5, 1]
        a.duration = 0.95
        a.repeatCount = .infinity
        a.timingFunctions = [CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeInEaseOut)]
        challengeIcon.layer.add(a, forKey: "pulse")
    }

    func hideChallengeIcon() {
        shownIcon = nil
        challengeIcon.layer.removeAnimation(forKey: "pulse")
        challengeIcon.isHidden = true
    }

    // Done pop --------------------------------------------------------------------------------

    /// Android showVerifiedInterstitial(): black pill, no icon, "Done", scale pop
    /// 1 → 1.08 → 1 (120 ms each). `completion` fires after 700 ms. The orchestrator also sets
    /// the overlay to `.success`, arc 0, and speaks "Done".
    func showDonePill(completion: @escaping () -> Void) {
        hideChallengeIcon()
        pill.backgroundColor = .black
        instructionLabel.textColor = .white
        instructionLabel.alpha = 1
        instructionLabel.text = "Done"
        currentInstruction = "Done"
        pill.layer.removeAllAnimations()
        pill.transform = .identity
        UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseInOut], animations: {
            self.pill.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
        }) { _ in
            UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseInOut]) { self.pill.transform = .identity }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: completion)
    }

    // Coach chip ------------------------------------------------------------------------------

    /// Show the lighting coach chip (e.g. "Face the light"), 150 ms fade-in.
    /// The orchestrator also speaks the text (Android does `voiceGuide.speak(text)` here).
    func showCoachChip(_ text: String) {
        coachChip.text = text
        coachChip.isHidden = false
        UIView.animate(withDuration: 0.15) { self.coachChip.alpha = 1 }
    }

    func hideCoachChip() {
        guard coachChip.alpha > 0 else { return }
        UIView.animate(withDuration: 0.15, animations: { self.coachChip.alpha = 0 }) { done in
            if done && self.coachChip.alpha == 0 { self.coachChip.isHidden = true }
        }
    }

    // Branding ---------------------------------------------------------------------------------

    /// Android setupBrandingSlot(). `clientName` must already be nil when the plan does not
    /// grant client text. Starts the 1200 ms dot pulse when the dot is visible.
    func configureBranding(tier: BrandingTier, clientName: String?, clientColor: UIColor? = nil, clientBold: Bool = true) {
        let name = clientName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasClient = !(name ?? "").isEmpty
        clientLabel.text = name
        clientLabel.textColor = clientColor ?? Self.brandTeal
        clientLabel.font = VerisUIResources.clientFont(size: 15, bold: clientBold)
        let dotHolder = brandDot.superview
        switch tier {
        case .verisOnly:
            poweredLabel.isHidden = false; wordmarkLabel.isHidden = false; dotHolder?.isHidden = false
            separatorLabel.isHidden = true; clientLabel.isHidden = true
        case .coBrand:
            poweredLabel.isHidden = false; wordmarkLabel.isHidden = false; dotHolder?.isHidden = false
            separatorLabel.isHidden = !hasClient; clientLabel.isHidden = !hasClient
        case .clientOnly:
            poweredLabel.isHidden = true; wordmarkLabel.isHidden = true; dotHolder?.isHidden = true
            separatorLabel.isHidden = true; clientLabel.isHidden = !hasClient
        }
        brandingRow.accessibilityLabel = [poweredLabel, wordmarkLabel, clientLabel]
            .filter { !$0.isHidden }.compactMap { $0.text ?? $0.attributedText?.string }.joined(separator: " ")
        startBrandDotPulse()
    }

    private func startBrandDotPulse() {
        brandDot.layer.removeAnimation(forKey: "pulse")
        guard brandDot.superview?.isHidden == false else { return }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 1.0; a.toValue = 0.2
        a.duration = 1.2
        a.autoreverses = true
        a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        brandDot.layer.add(a, forKey: "pulse")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Core Animation drops infinite animations when the view leaves the window.
        if window != nil { startBrandDotPulse() }
    }
}

/// UILabel with padding (coach chip).
final class PaddedLabel: UILabel {
    var insets = UIEdgeInsets.zero { didSet { invalidateIntrinsicContentSize() } }
    override func layoutSubviews() { super.layoutSubviews(); layer.cornerRadius = bounds.height / 2 }
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }
    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + insets.left + insets.right, height: s.height + insets.top + insets.bottom)
    }
}
