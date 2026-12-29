# Architecture

Three layers; each depends only on those above it.

- **`FlowerPasswordCore/`**: Swift package (Swift 6 tools), pure logic. `FlowerPassword.swift` (the derivation; frozen, see AGENTS.md), `PublicSuffix.swift` (registrable domain from the bundled `public_suffix_list.dat`), `TextUtilities.swift`.
- **`FlowerPasswordDomain`**: second target of the same package, no AppKit. `Settings` (preferences, write-through to the injected `UserDefaults`), `Session` (memory password + distinction code, in memory only, plus URL prefill), `PanelLayout`/`PanelPlacement` (pure geometry), and the boundary orchestration (`PasswordDelivery`, `ClipboardGuard`, `ShortcutChanger`). These see the system only through the `Ports.swift` protocols, so `swift test` covers them with fakes.
- **`FlowerPassword/`**: app target (Xcode project), main-actor default isolation. `Composition.swift` builds the object graph once; `AppDelegate.swift` only holds it. `UI/`: the AppKit panel form; applies `PanelLayout` frames, observes `Settings`/`Session` via `withObservationTracking`. `Shell/`: system adapters implementing the Domain ports (`SystemPasteboard`, `AutoTypeService`, `HotkeyManager`, `SystemDeliveryNotifier`), plus status item, floating panel, browser URL reader, `AutoLaunch` (the launch-at-login `LoginItem` adapter), `AppRelauncher` (the restart adapter), dialogs, `Updater` (Sparkle).

## Object graph

`AppDelegate` builds one `Composition` and keeps it for the process. `Composition` retains the long-lived objects and connects them; no other type constructs an app-level service.

- `Composition` owns the `HotkeyManager`, the `AutoLaunch` adapter, the single `Updater`, the `ClipboardGuard`, and the `PanelController`/`StatusItemController` pair, and builds the `Session`, one `AutoTypeService`, the `PasswordDelivery`, and the `ShortcutChanger`. The one `AutoTypeService` supplies the panel's capture action and the `PasswordDelivery`'s `AutoTyper`; the one `Updater` supplies the menu's check-for-updates action.
- Capture ownership: the panel calls the injected capture action before it opens; that action is `AutoTypeService.capturePreviousApp()`, which stores the previously frontmost app (ignoring the app itself) and nothing else. Keystrokes follow the frontmost application, so the app is the whole target; focused fields are never captured or compared, because focused-element identity over Accessibility is not dependable across browsers (Chrome errors on the first Accessibility query of its lifetime, Firefox enables its tree only for recognised clients) and the panel holds key status while open, so focus cannot move elsewhere within the app without dismissing it. The same `AutoTypeService` instance performs delivery through `AutoTyper`: a new `type(_:fallback:delivered:)` cancels an older pending task, activates the app, and starts a task that rechecks through `AutoTypeGuard` (target still frontmost, secure input not held by another process, Accessibility trust) before posting, and it calls the fallback that copies to the clipboard when typing cannot be delivered. The check and the posting are separate events, so a routing change in between is not observable. The panel does not read trust or type text itself.
- `PanelController` receives `Settings`, `Session`, `PasswordDelivery`, one main-actor capture action, and two ordered collections of main-actor prefill readers (`PrefillReader = @MainActor (TimeBudget) -> String?`). It calls the capture action, starts one shared monotonic budget, runs the pre-activation readers with it, shows the panel, then runs the post-display readers, and passes both result groups to `Session.prefillKey(from:)`. `Composition` wires the browser reader into the pre-activation group and the clipboard reader into the post-display group; each closure reads the frontmost app or pasteboard only when invoked. The panel does not read the pasteboard or look up the frontmost app for prefill.
- `StatusItemController` receives a main-actor check-for-updates action, a main-actor relaunch action, and a `LoginItem` (an internal contract in `StatusItemController.swift`: live `isEnabled`, throwing `set(_:)`). It reads `isEnabled` when building the menu and again when toggling; a failed `set` is reported through `Dialogs.autoLaunchFailed` with the system error detail. `AutoLaunch` implements the contract over `SMAppService.mainApp`. The controller decides whether a language change needs a restart and invokes the relaunch action once on confirmation; `Shell/AppRelauncher.swift` owns how: a detached shell waits for this process to exit, then reopens the bundle, and a launch failure is logged without terminating. Opening the menu invokes none of these actions; only the explicit command does.

## Cross-file flows

### Localization

- `FlowerPassword/Localizable.xcstrings` is the only UI-string source: `en` (source), `zh-Hans`, `zh-Hant`. The brand name and language names (English, 简体中文, 繁體中文) stay out of it.
- Every entry is `extractionState: manual`. `STRING_CATALOG_GENERATE_SYMBOLS` makes each key a `LocalizedStringResource` symbol: call sites read `String(localized: .memoryPassword)`, format specifiers become arguments (`.shortcutRegistrationFailed(shortcut)`), and a missing key fails to compile.
- The language resolves once at launch via `Bundle.main`. `Shell/LanguagePreference.swift` writes the menu choice to `AppleLanguages` in the app's own defaults domain (the value System Settings › Language & Region › Applications writes), then relaunches.

### Updates (Sparkle)

- `Shell/Updater.swift` wraps `SPUStandardUpdaterController`. `Info.plist` sets `SUFeedURL` (`releases/latest/download/appcast.xml`) and `SUPublicEDKey`, and disables scheduled checks and profiling: the feed is fetched only on "Check for Updates", which the menu invokes through the injected `checkForUpdates` action.
- Sparkle compares `CFBundleVersion`, so it tracks `MARKETING_VERSION`; a separate, never-bumped build number would make every release look older.
- `release.yml` writes the commits since the previous release tag reachable from the tagged commit (`git tag --merged <tag>^`) to `FlowerPassword-<version>.md`, runs `generate_appcast --embed-release-notes` with the `ED25519_PRIVATE_KEY` secret so the update dialog shows the changelog, and fails if the appcast lacks `sparkle:edSignature` (the tool itself only warns when the key mismatches `SUPublicEDKey`).

### Code signing

- CI re-signs with one fixed self-signed certificate (`SIGNING_CERTIFICATE_P12` / `SIGNING_CERTIFICATE_PASSWORD` secrets, consumed by `scripts/release.sh`). The designated requirement becomes `identifier + certificate leaf`, not a per-build cdhash, so TCC grants (Accessibility for auto-type) survive updates. **Never rotate it**: every user would have to re-grant Accessibility. Backup/restore/recreate: [release-signing.md](release-signing.md).
- `scripts/release.sh` re-signs Sparkle's nested code inside-out with the same identity. The app carries `com.apple.security.cs.disable-library-validation`: a self-signed identity has no Team ID, so the hardened runtime would otherwise refuse `Sparkle.framework` and the Release app aborts at launch. Debug builds stay ad-hoc signed without re-signing Sparkle and hide this.
- Local builds without `SIGNING_IDENTITY` stay ad-hoc.

### Releasing

- Bump `MARKETING_VERSION` in `Config/Version.xcconfig` (shared by Debug and Release), then push a `v*` tag; CI fails unless the tag matches `CFBundleShortVersionString`.
- On success CI publishes the GitHub release (zip + `appcast.xml`) and bumps the Homebrew cask in `xlsdg/homebrew-tap`. The cask checksum always comes from the archive downloaded back from the release, not from the runner's rebuild, so a re-run cannot pair a published zip with a different build's hash.
- A partial publish (release exists, asset missing) can't be repaired by re-running: delete the release, then re-run.

### UI tests

- `FlowerPasswordUITests/` drives the real app via XCUITest, including an accessibility audit of the panel in both themes. CI runs them on every push to main and every PR (`test.yml`); `scripts/release.sh` runs them before every release.
- Launched with `--ui-testing`, the app uses the private `org.xlsdg.flowerpassword.uitests` defaults suite (wiped at launch unless `--keep-defaults`), skips the global hotkey, and draws the panel tint opaque so the contrast audit measures the palette, not the desktop.
- Debug builds use bundle id `org.xlsdg.flowerpassword.debug`, so a test run never touches an installed release copy.
- Elements are found by accessibility identifier (`statusItem`, `password`, `key`, …).
- Clipboard safety: launch snapshots all pasteboard items (every type and data), and teardown restores them only when the current contents are the ones the test itself wrote; a copy the user made during the run is left alone.
- Manual only (they need permissions, change system state, or hit the network): global shortcut, auto-type (including switching to another app before delivery and seeing the clipboard fallback), launch at login, updates. Specifically: opening the panel from the shortcut and from the status item returns focus to the expected field; Safari/Chromium first-use Automation does not dismiss the panel; Gecko prefill with Accessibility granted, and no Gecko prefill prompt with Accessibility denied; revoking Accessibility stops automatic typing, updates the menu checkmark, and falls back to the clipboard; a manual update check fetches the feed; login-item registration changes state and can be toggled back.
- `.github/workflows/test.yml` runs a grep check that rejects forbidden imports and cross-feature identifiers across the targets and shell adapters. It is a text boundary only; ownership, timing, and capture decisions stay a manual review.

### Browser tab / clipboard → distinction code

- On panel show, the first URL from the frontmost browser's active tab, then the clipboard, is reduced to its registrable domain (`PublicSuffix`, warmed lazily off the main thread at launch) and prefilled as the distinction code.
- `Shell/BrowserURLReader.swift` asks Safari and Chromium browsers over Apple Events (needs the `com.apple.security.automation.apple-events` entitlement, which `scripts/release.sh` must pass again when re-signing); for Gecko browsers it reads the `AXWebArea` URL, only if Accessibility is already granted, checked with the nonprompting `AXIsProcessTrusted()`. Automation permission and Accessibility trust are separate; prefill never prompts for Accessibility. Every read checks the shared `TimeBudget`: the AppleScript timeout is set to the remaining time, and the AX walk clips each messaging timeout to the remaining time and stops between nodes. A first-use Automation prompt itself is not bounded.
- It runs before the panel activates; otherwise a first-use Automation prompt would dismiss the panel.
- The panel's prefill order is: capture the previous app, read the pre-activation sources (browser) once in order, position/activate/order front, read the post-display sources (clipboard) once in order even when an earlier candidate exists, let `Session` parse and select the first usable candidate, then request focus. Both groups stay local to one opening; empty groups are valid.
