/// When to offer the one-time password-free setup on a toggle that would otherwise ask for the
/// administrator password (the sudoers rule is missing).
///
/// The first such toggle always offers it. "Just this once" is respected: the offer comes back once
/// more after `askAgainAfter` further password toggles, and never after the second "Just this once".
/// The menu keeps showing the setup line the whole time the rule is missing, so it stays one click away.
public struct SetupOffer: Equatable, Sendable {
    public static let askAgainAfter = 5
    public static let maxDeclines = 2

    public private(set) var declines: Int
    /// Password toggles since the last "Just this once" (or since install, before any decline).
    public private(set) var passwordToggles: Int

    public init(declines: Int = 0, passwordToggles: Int = 0) {
        self.declines = max(0, declines)
        self.passwordToggles = max(0, passwordToggles)
    }

    /// Whether to show the offer before this toggle's password prompt.
    public func shouldOffer(ruleInstalled: Bool) -> Bool {
        guard !ruleInstalled else { return false }
        if declines == 0 { return true }
        return declines < Self.maxDeclines && passwordToggles >= Self.askAgainAfter
    }

    /// The owner chose "Just this once".
    public mutating func declined() {
        declines += 1
        passwordToggles = 0
    }

    /// A toggle went through the administrator password prompt (not cancelled).
    public mutating func toggledWithPassword() {
        passwordToggles += 1
    }
}
