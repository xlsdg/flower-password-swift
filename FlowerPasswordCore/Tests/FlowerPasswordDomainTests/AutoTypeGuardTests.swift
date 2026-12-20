import Testing

@testable import FlowerPasswordDomain

@Suite("AutoTypeGuard")
struct AutoTypeGuardTests {
    private func canType(
        active: Bool = true, frontmost: Bool = true, focusMatches: Bool = true,
        secureInput: Bool = false, trusted: Bool = true
    ) -> Bool {
        AutoTypeGuard.canType(
            targetIsActive: active, targetIsFrontmost: frontmost,
            focusMatchesTarget: focusMatches, secureInputEnabled: secureInput, trusted: trusted)
    }

    @Test("types only when every check holds")
    func allChecksHold() {
        #expect(canType())
    }

    @Test("a focus that no longer matches the captured field blocks typing")
    func focusMismatch() {
        #expect(canType(focusMatches: false) == false)
    }

    @Test("each remaining check blocks typing on its own")
    func eachCheckBlocks() {
        #expect(canType(active: false) == false)
        #expect(canType(frontmost: false) == false)
        #expect(canType(secureInput: true) == false)
        #expect(canType(trusted: false) == false)
    }
}
