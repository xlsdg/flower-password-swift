/// What must hold when keystrokes are posted. Focus matching is best effort:
/// the check and the posting are separate events, so a focus change in
/// between cannot be observed.
public enum AutoTypeGuard {
    /// Secure input is process-wide: browsers turn it on for their own password
    /// fields, which is where typed passwords are meant to land. Only another
    /// process holding it blocks typing, and an unknown owner counts as another.
    public static func canType(
        targetIsActive: Bool,
        targetIsFrontmost: Bool,
        focusMatchesTarget: Bool,
        secureInputEnabled: Bool,
        secureInputOwnerPID: Int32?,
        targetPID: Int32,
        trusted: Bool
    ) -> Bool {
        let secureInputOwnedByOther = secureInputEnabled && secureInputOwnerPID != targetPID
        return targetIsActive && targetIsFrontmost && focusMatchesTarget && !secureInputOwnedByOther
            && trusted
    }
}
