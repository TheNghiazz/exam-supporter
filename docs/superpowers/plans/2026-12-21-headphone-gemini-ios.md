# Headphone Gemini iOS Implementation Plan

> **For agentic workers** use superpowers:executing-plans in this session. Complete tasks in order and keep verification evidence.

**Goal** Build a personal iOS app for compatible headphones, with independent Gemini questions, explicit playback and GitHub IPA builds.

**Architecture** A Foundation-only Swift package owns signal recognition, state transitions and Gemini HTTP. A SwiftUI application owns microphone, Speech, audio routing and Keychain adapters. GitHub macOS CI runs the package tests, simulator tests and device compilation, then packages an unsigned IPA or signs with user-provided secrets.

**Tech Stack** Swift 5.9, iOS 17, SwiftUI, AVFoundation, Speech, Security, URLSession, XCTest, XcodeGen, GitHub Actions.

**Spec** `docs/superpowers/specs/2026-12-21-headphone-gemini-design.md`

## Global Constraints

- Compatible headphones from all manufacturers, with no universal gesture guarantee.
- No continuous microphone recording while waiting and no silent audio loop.
- No conversation history, no secret in source or logs.
- Read only after a new trigger following the result notification.
- Real headphone and signed install acceptance remains a device test.

## Task 1 — Core behavior and API contract

Files are `Package.swift`, `Sources/HeadphoneCore/{Control,SpeechTiming,GeminiClient}.swift`, `Tests/HeadphoneCoreTests/{ControlTests,GeminiTests}.swift`.

Interfaces are `VolumeTrigger.feed(_:at:) -> Bool`, `Conversation.trigger() -> ConversationAction`, `SpeechTiming.observe(_:at:)`, `SpeechTiming.shouldFinish(at:) -> Bool`, and `GeminiClient.ask(question:key:model:) async throws -> GeminiAnswer`.

- [ ] Write failing XCTest cases for volume pairs, timeout, reversal, non-overlapping pairs, ignored processing triggers, playback gating and speech deadlines.
- [ ] Define HTTP tests with URLProtocol fixtures. Assert `POST /v1beta/interactions`, `store=false`, `generation_config.thinking_level=high`, no previous ID and text extracted only from `model_output` steps.
- [ ] Commit the tests with the initial CI configuration, push and observe failure because production types are absent.
- [ ] Implement the behavior and rerun CI to pass. Never call a paid Gemini endpoint during tests.

The HTTP success fixture uses `{"status":"completed","steps":[{"type":"model_output","content":[{"type":"text","text":"Xin chào"}]}]}`. A 429 response must produce a quota error. A response with thought steps only must never be read aloud.

## Task 2 — Audio adapters and app orchestration

Files are `App/{AudioService,SpeechCapture,SignalMonitor,KeychainStore,AppModel}.swift`.

Interfaces are a MainActor app model with `start()`, `trigger()`, `stop()` and published state. Audio routing requires a Bluetooth HFP or wired headset microphone and external headphone output. Signal diagnostics remain usable without an API key.

- [ ] Implement adapters with asynchronous cancellation and session generation checks so stopped tasks cannot update a new session.
- [ ] Add tests for timing termination, stale events and transitions in the Foundation core. Observe failures before implementation.
- [ ] Gate playback and recording on the real audio route. Abort on disconnection or interruption. No phone microphone fallback.
- [ ] Use short generated audible tones and await tone completion before capture. Release microphone resources when capture ends.
- [ ] Store API key with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` and expose no key in diagnostics.

## Task 3 — SwiftUI app and iOS project

Files are `App/{HeadphoneAIApp,ContentView,SettingsView}.swift`, `App/Info.plist`, `project.yml`, `README.md`.

- [ ] Show state, selected route, question, answer, a manual trigger and stop button.
- [ ] Provide signal diagnostics, model/key settings, timing controls and clear microphone privacy notices.
- [ ] Generate Xcode project from `project.yml`, with local HeadphoneCore package and a hosted test target using the same behavioral tests.
- [ ] Build simulator and device targets on GitHub, fixing actual compiler errors until both succeed.

## Task 4 — IPA delivery and verification

Files are `.github/workflows/ios.yml`, `scripts/{ci-test.sh,package-unsigned.sh,sign-ipa.sh,prepare-signing.py}`, `docs/INSTALL.md` and tests for profile validation.

- [ ] Every push runs tests and emits a clearly labelled unsigned IPA for subsequent external signing.
- [ ] Manual signed builds read P12 and provisioning profile from repository secrets. Derive exact team and app ID from the profile, validate expiry and distribution method, install in temporary keychain, and clean up always.
- [ ] Test profile metadata parsing against synthetic plist fixtures without real credentials.
- [ ] Run `python -m unittest discover -s PythonTests -v`, shell syntax checks on CI, `swift test`, simulator tests, simulator build and unsigned device packaging.
- [ ] Push completed work to main after successful branch checks, verify final workflow status and link artifacts. Report any missing signing secrets and untested hardware behavior.

## Sources verified before implementation

- https://aistudio.google.com/docs/whats-new-gemini-helium
- https://aistudio.google.com/docs/interactions-overview
- https://aistudio.google.com/api-reference/interactions-api/create-interaction
- https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications

## Execution notes

The dedicated clone has no user code or existing tests. Implementation takes place on `feature/headphone-gemini-ios`. Windows has no Swift or Xcode, so Swift red/green and iOS build evidence must come from GitHub macOS runners. No extra worktree is needed for this dedicated task clone.
