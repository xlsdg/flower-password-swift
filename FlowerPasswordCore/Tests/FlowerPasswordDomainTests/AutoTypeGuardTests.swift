import Testing

@testable import FlowerPasswordDomain

@Suite("AutoTypeGuard")
struct AutoTypeGuardTests {
    private let targetPID: Int32 = 100

    private func canType(
        active: Bool = true, frontmost: Bool = true, focusMatches: Bool = true,
        secureInput: Bool = false, secureInputOwner: Int32? = nil, trusted: Bool = true
    ) -> Bool {
        AutoTypeGuard.canType(
            targetIsActive: active, targetIsFrontmost: frontmost,
            focusMatchesTarget: focusMatches, secureInputEnabled: secureInput,
            secureInputOwnerPID: secureInputOwner, targetPID: targetPID, trusted: trusted)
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
        #expect(canType(trusted: false) == false)
    }

    @Test("secure input held by the target allows typing into its own field")
    func secureInputByTarget() {
        #expect(canType(secureInput: true, secureInputOwner: targetPID))
    }

    @Test("secure input held by another process or an unknown owner blocks typing")
    func secureInputByOther() {
        #expect(canType(secureInput: true, secureInputOwner: targetPID + 1) == false)
        #expect(canType(secureInput: true, secureInputOwner: nil) == false)
    }
}
