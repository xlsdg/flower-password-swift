/// What must hold when keystrokes are posted. The system routes posted
/// keystrokes to the frontmost application's focused element; the application
/// is the only routing fact that is reliable across apps and browsers, so the
/// guard checks the application, not the field. The check and the posting are
/// separate events, so a routing change in between cannot be observed.
public enum AutoTypeGuard {
    /// Secure input is process-wide: browsers turn it on for their own password
    /// fields, which is where typed passwords are meant to land. Only another
    /// process holding it blocks typing, and an unknown owner counts as another.
    public static func canType(
        targetIsFrontmost: Bool,
        secureInputEnabled: Bool,
        secureInputOwnerPID: Int32?,
        targetPID: Int32,
        trusted: Bool
    ) -> Bool {
        let secureInputOwnedByOther = secureInputEnabled && secureInputOwnerPID != targetPID
        return targetIsFrontmost && !secureInputOwnedByOther && trusted
    }
}
