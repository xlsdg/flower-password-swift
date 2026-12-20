import Testing

@testable import FlowerPasswordDomain

@MainActor
@Suite("ShortcutChanger")
struct ShortcutChangerTests {
    private let settings = makeSettings()
    private let registry = FakeRegistry()
    private var failures: FailureLog

    @MainActor
    final class FailureLog {
        var shortcuts: [ShortcutOption] = []
    }

    init() {
        failures = FailureLog()
    }

    private func makeChanger() -> ShortcutChanger {
        let log = failures
        return ShortcutChanger(settings: settings, registry: registry) { log.shortcuts.append($0) }
    }

    @Test("persists a shortcut the system accepts")
    func accepted() {
        makeChanger().change(to: .commandShiftF)
        #expect(settings.shortcut == .commandShiftF)
        #expect(failures.shortcuts.isEmpty)
    }

    @Test("choosing the current shortcut does nothing once it is registered")
    func unchanged() {
        let changer = makeChanger()
        changer.registerCurrent()
        let count = registry.registered.count
        changer.change(to: settings.shortcut)
        #expect(registry.registered.count == count)
    }

    @Test("choosing the current shortcut retries after launch registration failed")
    func retriesFailedCurrent() {
        registry.refused = [.commandOptionS]
        let changer = makeChanger()
        changer.registerCurrent()
        #expect(changer.registeredShortcut == nil)
        registry.refused = []
        changer.change(to: .commandOptionS)
        #expect(registry.registered == [.commandOptionS, .commandOptionS])
        #expect(changer.registeredShortcut == .commandOptionS)
        #expect(failures.shortcuts == [.commandOptionS])
    }

    @Test("a refused shortcut is reported and the previous one is restored")
    func refusedRestoresPrevious() {
        registry.refused = [.commandShiftF]
        let changer = makeChanger()
        changer.change(to: .commandShiftF)
        #expect(settings.shortcut == .commandOptionS)
        #expect(registry.registered == [.commandShiftF, .commandOptionS])
        #expect(changer.registeredShortcut == .commandOptionS)
        #expect(failures.shortcuts == [.commandShiftF])
    }

    @Test("when the previous shortcut cannot be restored either, both failures are reported")
    func restoreFails() {
        registry.refused = [.commandShiftF, .commandOptionS]
        makeChanger().change(to: .commandShiftF)
        #expect(failures.shortcuts == [.commandShiftF, .commandOptionS])
    }

    @Test("registerCurrent reports a refused launch shortcut")
    func launchRefused() {
        registry.refused = [.commandOptionS]
        makeChanger().registerCurrent()
        #expect(failures.shortcuts == [.commandOptionS])
    }
}
