# Conventions

How to add code; [architecture.md](architecture.md) describes what exists. `swift-format` enforces formatting; review holds the rest.

## Layering

Pick the layer before writing code:

- **Pure algorithms → `FlowerPasswordCore`.** No AppKit, no state.
- **State and orchestration → `FlowerPasswordDomain`.** Anything with branching that decides what happens. Reaches the system only through the `Ports.swift` protocols and gets a `swift test` unit test with fakes. Logic left in `FlowerPassword/` is covered only by the UI tests.
- **System adapters → `Shell/`.** Implement those protocols. Thin: no decisions worth a unit test.
- **Views → `UI/`.** Thin observers of `Settings` and `Session`; frames come from `PanelLayout`; no business logic.
- **Wiring → `Composition.swift`.** The only place that constructs the object graph.

## Dependency contract

`AppDelegate` owns launch configuration, defaults selection, and termination. `Composition` chooses implementations, connects them, and retains long-lived objects. No component looks up the composition root, and `Composition` does not choose a password delivery fallback, interpret URLs, or decide how a menu action fails.

| Owner | May use | Must not use |
| --- | --- | --- |
| Core | deterministic algorithms, text utilities, bundled suffix data | Domain, AppKit, app services |
| Domain | Core, Foundation, Observation, state, geometry, decisions, narrow system ports | AppKit, Sparkle, concrete app adapters |
| UI | AppKit, presentation helpers, observed `Settings` and `Session` | service creation, delivery policy |
| Shell controllers | AppKit lifecycle, UI, stable use cases, injected capabilities | choosing replaceable service implementations |
| Shell adapters | the system APIs of their own feature and the contracts they implement | unrelated feature adapters, cross-feature policy |

Pick the narrowest connection that represents the work:

- Call pure functions and stable value types directly: `FlowerPassword`, `PublicSuffix`, `TextUtilities`, `PanelLayout`, `PanelPlacement` stay concrete.
- Inject `Settings` and `Session` directly, one owner per piece of state. Pass defaults explicitly inside the app and tests; the public `Settings` initializer keeps its `.standard` default for compatibility.
- Inject one main-actor closure for one independent action. Use a small consumer-owned protocol for related operations that share state. Shell-only contracts stay internal next to the consumer; only Domain capabilities belong in `Ports.swift`.
- Retain `ClipboardStore`, `Clipboard`, `AutoTyper`, `DeliveryNotifier`, and `HotkeyRegistering`. Reuse the existing fakes; do not widen `AutoTyper` to carry panel lifecycle events.
- Keep all AppKit access on the main actor. Name the owner of every escaping closure or task, avoid capturing `Composition` from objects it owns, and keep callbacks to their owners weak.

### Review criteria

- The change replaces or adds one capability through its consumer and its wiring, without edits to unrelated features. Replacing a service touches its implementation, `Composition`, and its tests. Adding a prefill source that fits the timing and candidate contract touches wiring only.
- No runtime plugin, registry, dependency injection framework, service locator, event bus, new package, protocol per class, or temporary adapter for a later phase.
- State has one owner; settings defaults are passed explicitly; no component constructs an app-level service outside `Composition`.
- A constructor lists what it truly needs. Declarations stay internal unless another target uses them.
- Deleting a feature removes its own UI, settings, wiring, packaging, and tests and needs no repairs elsewhere.

A CI check in `.github/workflows/test.yml` guards the import and reference boundaries above. It matches identifiers and import declarations; ownership, timing, and capture decisions stay a manual review.

## Adding, replacing, or deleting a feature

- **Add a prefill source.** Append a main-actor reader returning an optional candidate string to the pre-activation or post-display collection in `Composition`. The reader reads system state when called. Do not edit the panel, `Session`, or the label derivation.
- **Replace a service.** Implement the consumer's contract (a `Ports.swift` protocol for Domain, or an internal contract beside a shell consumer) and change the wiring in `Composition` plus its tests. Replacing auto-type means one substitute supplies both the panel's capture action and `PasswordDelivery`'s `AutoTyper`; replacing the clipboard store or notifier stays behind the existing fakes and needs no AppKit tests.
- **Delete a feature.** Remove its UI, settings keys and defaults handling, wiring, packaging, and tests. Nothing outside that feature should need repair; if it does, the boundary was crossed.
- **Keep the guard honest.** Update the patterns in `.github/workflows/test.yml` when a scoped file or contract changes. Do not weaken it to make a reference compile.

## Style

- `.swift-format`: 4-space indent, 120 columns, import order untouched (Apple and project imports are grouped by hand). Plain `lint` exits 0 even with findings; `--strict` is what makes it a check.
- Release and Debug builds treat Swift warnings as errors.
- `///` doc comments only for a WHY the code can't show: a non-obvious invariant, a perf reason for stored vs. computed, a subtlety a reviewer would ask about. `Settings.swift` is the calibration.
- Group related constants in a nested `enum` (e.g. `Settings.Keys` for `UserDefaults` keys).

## Adding a persisted setting

Follow `FlowerPasswordCore/Sources/FlowerPasswordDomain/Settings.swift`:

1. Add the key to `Settings.Keys`.
2. Add the `var`, with `didSet { defaults.set(...) }` if it persists.
3. Load it in `init(defaults:)` with a safe fallback for a missing/invalid value; cover the fallback in `SettingsTests`.
4. If user-facing, add a manual `Localizable.xcstrings` entry with a comment and `en`, `zh-Hans`, `zh-Hant` values, and use its generated symbol (`String(localized: .key)`). One sentence per entry with format specifiers for the variable parts; numbers and sizes go through `formatted(_:)`.
5. Wire the control into `PanelFormView.swift`, reading/writing `Settings` directly (no view model).

## Tests

- New Core logic → `FlowerPasswordCoreTests/`; new Domain logic → `FlowerPasswordDomainTests/`. Match the siblings' swift-testing `@Suite`/`@Test` style.
- Domain tests never wait on the clock: use a zero delay, then `await` the task (`ClipboardGuard.pendingClear`) or cancel it.
- User-visible app behavior (panel, menu, clipboard, settings) → `FlowerPasswordUITests/`. Logic stays in the package with unit tests.

## Public suffix list

`FlowerPasswordCore/Sources/FlowerPasswordCore/Resources/public_suffix_list.dat` is vendored from https://publicsuffix.org/list/public_suffix_list.dat. To refresh it, replace the file with the latest download and keep its header intact (`VERSION` and `COMMIT` identify the data), then run `swift test --package-path FlowerPasswordCore --filter PublicSuffixTests`.

## Accessibility

- Every control has a VoiceOver name: `setAccessibilityLabel` when the visible title is a symbol, a masked value, a bare URL, or a placeholder that disappears once the field has text.
- Every new control gets an accessibility identifier; the UI tests find elements by it, so keep identifiers stable when renaming views.
- Text meets WCAG AA (4.5:1; 3:1 for large text) against the opaque tint in both palettes. The color values live in `FlowerPasswordCore`'s `PaletteColors` and `PaletteColorsTests` pins the ratios; the UI-test audit checks pixels on Retina only (1x displays, like CI's, skip it). Small interactive text uses the link or button background color, not the brand title color. The translucent panel falls back to an opaque tint under Reduce Transparency; new translucent surfaces do the same.
- Actions that hide the panel announce their outcome via `NSAccessibility.post(… .announcementRequested …)`.

## Commits

Conventional-Commits-lite, lowercase imperative (see `git log --oneline`):

```
<type>: <what changed, why if not obvious>
```

Types: `feat`, `fix`, `refactor`, `docs`, `chore`, `ci`. A version bump is its own `chore: bump version to X.Y.Z` commit.

## Before shipping

- Unit tests, UI tests, and `swift-format lint --strict` all pass (commands in AGENTS.md).
- Every catalog entry is translated; this prints `[]`:
  `jq '[.strings | to_entries[] | select(.value.localizations["zh-Hans"].stringUnit.state != "translated" or .value.localizations["zh-Hant"].stringUnit.state != "translated") | .key]' FlowerPassword/Localizable.xcstrings`
- Release/update chain touched → re-read Updates, Code signing, and Releasing in architecture.md.
