import Foundation
import ShutAwakeCore

/// Reads and changes the real system setting. Never caches: every read runs pmset.
enum Power {
    static let pmset = "/usr/bin/pmset"
    static let sudo = "/usr/bin/sudo"

    struct RunResult {
        var status: Int32
        var stdout: String
        var stderr: String
    }

    @discardableResult
    static func run(_ path: String, _ args: [String]) -> RunResult {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch {
            return RunResult(status: -1, stdout: "", stderr: "\(error)")
        }
        let o = out.fileHandleForReading.readDataToEndOfFile()
        let e = err.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return RunResult(status: p.terminationStatus,
                         stdout: String(decoding: o, as: UTF8.self),
                         stderr: String(decoding: e, as: UTF8.self))
    }

    static func readState() -> SleepState {
        let r = run(pmset, ["-g"])
        guard r.status == 0 else { return .unknown }
        return PmsetParser.sleepState(fromPmsetG: r.stdout)
    }

    static func readBattery() -> BatteryInfo {
        PmsetParser.battery(fromPmsetBatt: run(pmset, ["-g", "batt"]).stdout)
    }

    /// Whether the one-time sudoers drop-in exists (under the current or the old name).
    /// Only a file-existence check — never runs sudo. The old-name file (LidAwake) grants exactly
    /// the same two commands, so it counts too.
    static var sudoersInstalled: Bool {
        [Sudoers.file, Sudoers.legacyFile].contains { FileManager.default.fileExists(atPath: $0) }
    }

    enum SetError: Error {
        case cancelled
        case failed(String)
    }

    /// Tries `sudo -n` (the password-free rule). Never prompts.
    static func setWithoutPrompt(_ on: Bool) -> Bool {
        run(sudo, ["-n", pmset, "-a", "disablesleep", on ? "1" : "0"]).status == 0
    }

    /// Fallback: macOS admin password dialog via AppleScript. Only call on an explicit user click.
    /// The command is a fixed literal — nothing user-controlled is interpolated.
    @MainActor
    static func setWithAdminPrompt(_ on: Bool) throws(SetError) {
        try runWithAdminPrompt(Sudoers.setCommand(on: on), prompt: L.adminPrompt(on: on))
    }

    /// Installs the password-free rule through the admin password dialog (asks once).
    @MainActor
    static func installSudoersWithAdminPrompt() throws(SetError) {
        guard let script = Sudoers.installScript(user: NSUserName()) else {
            throw .failed(L.unsafeUserName(NSUserName()))
        }
        try runWithAdminPrompt(script, prompt: L.setupPrompt)
    }

    /// The first toggle's "Set up" choice: turns on/off and installs the rule with ONE admin password dialog.
    /// Throws `.failed` if the rule could not be installed; the toggle itself runs first, so re-read pmset.
    @MainActor
    static func setAndInstallSudoersWithAdminPrompt(_ on: Bool) throws(SetError) {
        guard let script = Sudoers.setAndInstallScript(user: NSUserName(), on: on) else {
            throw .failed(L.unsafeUserName(NSUserName()))
        }
        try runWithAdminPrompt(script, prompt: L.setAndInstallPrompt(on: on))
    }

    /// Removes the password-free rule through the admin password dialog.
    @MainActor
    static func removeSudoersWithAdminPrompt() throws(SetError) {
        try runWithAdminPrompt(Sudoers.uninstallScript, prompt: L.removePrompt)
    }

    /// Whether `sudo -n` now accepts the pmset command (lists the rule; does NOT run pmset).
    static var sudoersWorks: Bool {
        run(sudo, ["-n", "-l", pmset, "-a", "disablesleep", "1"]).status == 0
    }

    /// Runs a fixed /bin/sh script as root via AppleScript `do shell script … with administrator privileges`,
    /// which shows the standard macOS administrator dialog.
    @MainActor
    private static func runWithAdminPrompt(_ shell: String, prompt: String) throws(SetError) {
        let source = "do shell script \(Sudoers.appleScriptString(shell)) with prompt \(Sudoers.appleScriptString(prompt)) with administrator privileges"
        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else { throw .failed("NSAppleScript init failed") }
        script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            if (errorInfo[NSAppleScript.errorNumber] as? Int) == -128 { throw .cancelled }
            throw .failed((errorInfo[NSAppleScript.errorMessage] as? String) ?? "\(errorInfo)")
        }
    }
}
