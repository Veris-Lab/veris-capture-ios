# Changelog

All notable changes are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Versioning follows [Semantic Versioning](https://semver.org/).

## [1.3.1] - 2026-12-08

### Fixed
- Capture no longer stalls on "Hold your phone upright" with the phone held upright.
  Camera frames already arrive upright, but the face detector was told they were
  rotated, so every face read as tilted by 90°. Frames are now read upright and
  un-mirrored everywhere: face detection, the liveness image samples and the
  returned face image (which is now upright and not mirrored).
- Head-turn and nod challenges now read the correct axis (they were swapped by the
  same rotation).
- Steady, real users are no longer failed as a "static image" after ~1.5 s. The
  thresholds now match the Android SDK.
- A good, steady face now reliably reaches the pass score; before, most good frames
  missed it by less than 0.01.
- The verification screen now opens even when the app is already showing a sheet or
  alert; before, nothing appeared and the completion never fired.
- Leaving the app mid-capture now ends the session with `cancelled` (as on Android),
  instead of leaving a frozen screen until the session timeout.
- If the verification screen can't be shown, startVerification now returns an error
  instead of never calling back.
- A result can no longer be followed by a second, different result from frames still
  in flight.
- Face proportion check uses the camera frame's shape, not the screen's, and no longer
  reads UI state off the main thread.
- Camera settings are applied only when the device supports them.

### Changed
- Capture screen now matches the Android SDK (same layout and colours as 1.4):
  - the camera shows only inside the oval (white outside it), with no black flash
    while the camera starts;
  - soft-white rim, a green progress arc while holding still and during challenges,
    a green burst when the challenges pass, and a green rim on success;
  - dark instruction pill on the top of the oval, with a pulsing icon for the
    blink / head-turn / nod challenges;
  - close button (returns `cancelled`) and a speaker button to turn voice guidance
    on or off;
  - "Powered by Veris" at the bottom on plans that show Veris branding (none on
    plans with branding removed);
  - SANDBOX badge when a sandbox key is used;
  - a short "Done" pop before the result is returned (about 0.7 s), with light
    haptics on the first good frame, when challenges pass and on success.
- Error messages returned to the app are plain English with no developer wording,
  so they are safe to show to end users: "Verification isn't ready yet",
  "This verification session has expired", "Verification is unavailable right now".
- The session timeout can no longer replace a result that is already being returned.

## [1.3.0] - 2026-06-13

### Fixed
- `VerisFeatureFlags` now models the full server feature set — `compare`,
  `compareQuotaRemaining`, `compareQuotaMonthly`, `scanEnabled`, `advancedConfig`,
  `facialLandmarkAnalysis`, `captureBranding`, `activeLivenessChallenges`, and
  capture/scan monthly limits. Previously only 8 flags were parsed, so the
  Flutter and React Native bridges had no compare/quota data to forward to the
  host app.
- `LicenseValidator` parses every feature field from `/v1/sdk/validate` using
  plan-tier defaults, and the offline cache now round-trips the complete flag
  set (was persisting only four legacy flags).

## [1.0.0] - 2026-03-26

### Added
- Initial release
- Face capture with 12-point quality gate
- Human face validation
- Passive liveness (LBP) - Regular and Pro plans
- Active dot-follow liveness challenges - Regular (1 round) and Pro (2-4 rounds)
- ECDSA-signed result payload
- Voice instructions (TTS, rate-limited, offline)
- Sandbox mode with badge indicator
- Swift Package Manager and CocoaPods support
- iOS 15.0+ support, Swift 5.9+
