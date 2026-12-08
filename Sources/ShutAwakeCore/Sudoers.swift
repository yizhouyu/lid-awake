// The password-free rule: /etc/sudoers.d/shut-awake lets one user run exactly
//     /usr/bin/pmset -a disablesleep 0
//     /usr/bin/pmset -a disablesleep 1
// with sudo and no password, and nothing else. Pure string building (no AppKit, no sudo) so it
// can be unit-tested; the app runs the scripts through the macOS administrator prompt.
// scripts/install-sudoers.sh writes the same rule from Terminal.

public enum Sudoers {
    public static let directory = "/etc/sudoers.d"
    public static let file = directory + "/shut-awake"
    /// The same rule under the app's old name (LidAwake). Replaced on install, removed on uninstall.
    public static let legacyFile = directory + "/lid-awake"

    /// Short macOS account names: letters, digits, `.`, `_`, `-`, not starting with `-`.
    /// Anything else is refused rather than quoted, because the name goes into a sudoers file.
    public static func isSafeUserName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, first != "-", name.utf8.count <= 64 else { return false }
        return name.unicodeScalars.allSatisfy { s in
            (s >= "a" && s <= "z") || (s >= "A" && s <= "Z") || (s >= "0" && s <= "9") || s == "." || s == "_" || s == "-"
        }
    }

    /// The lines of the sudoers drop-in for `user` (callers check `isSafeUserName` first).
    public static func ruleLines(user: String) -> [String] {
        [
            "# Installed by ShutAwake. Lets \(user) switch lid-closed sleep on/off without a password.",
            "# Only these two exact commands are allowed. Remove with: sudo rm \(file)",
            "\(user) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1",
        ]
    }

    /// The one command that turns lid-closed sleep off (0) or on (1). A fixed literal.
    public static func setCommand(on: Bool) -> String {
        "/usr/bin/pmset -a disablesleep \(on ? "1" : "0")"
    }

    /// A /bin/sh script, run as root once through the administrator prompt, that installs the rule:
    /// write it to a root-owned temp file, check it with `visudo -cf`, install it root:wheel 0440,
    /// re-check the whole configuration with `visudo -c` (removing it again on failure), and only
    /// then drop the old-name copy. Returns nil for a user name that isn't safe to put in sudoers.
    public static func installScript(user: String) -> String? {
        installBody(user: user).map { "set -eu\n" + $0 }
    }

    /// The first toggle's "Set up" choice: turn on/off AND install the rule in one root script, so the
    /// owner sees one administrator prompt instead of two. The toggle runs first: it is what the owner
    /// clicked, so it happens even if the rule then fails its checks (the script still exits non-zero,
    /// and the install keeps every check of `installScript`).
    public static func setAndInstallScript(user: String, on: Bool) -> String? {
        installBody(user: user).map { "set -eu\n" + setCommand(on: on) + "\n" + $0 }
    }

    private static func installBody(user: String) -> String? {
        guard isSafeUserName(user) else { return nil }
        // Every line is single-quoted; none of them contains a single quote (checked by the user-name rule).
        let quoted = ruleLines(user: user).map { "'\($0)'" }.joined(separator: " ")
        return """
        T=$(/usr/bin/mktemp /tmp/shut-awake-sudoers.XXXXXX)
        trap '/bin/rm -f "$T"' EXIT
        /usr/bin/printf '%s\\n' \(quoted) > "$T"
        /usr/sbin/visudo -cf "$T" >/dev/null
        /bin/mkdir -p \(directory)
        /usr/bin/install -m 0440 -o root -g wheel "$T" \(file)
        if ! /usr/sbin/visudo -c >/dev/null 2>&1; then
          /bin/rm -f \(file)
          echo 'The sudoers check failed, so the rule was removed again.' >&2
          exit 1
        fi
        /bin/rm -f \(legacyFile)
        """
    }

    /// Removes the rule (current and old name). Run as root through the administrator prompt.
    public static let uninstallScript = "/bin/rm -f \(file) \(legacyFile)"

    /// Wraps a shell script for AppleScript's `do shell script … with administrator privileges`.
    public static func appleScriptString(_ shell: String) -> String {
        "\"" + shell.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
