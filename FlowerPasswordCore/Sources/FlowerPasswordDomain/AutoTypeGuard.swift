/// What must hold when keystrokes are posted. Focus matching is best effort:
/// the check and the posting are separate events, so a focus change in
/// between cannot be observed.
public enum AutoTypeGuard {
    public static func canType(
        targetIsActive: Bool,
        targetIsFrontmost: Bool,
        focusMatchesTarget: Bool,
        secureInputEnabled: Bool,
        trusted: Bool
    ) -> Bool {
        targetIsActive && targetIsFrontmost && focusMatchesTarget && !secureInputEnabled && trusted
    }
}
