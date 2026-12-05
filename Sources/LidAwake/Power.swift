import Foundation
import LidAwakeCore

/// Reads and changes the real system setting. Never caches: every read runs pmset.
enum Power {
    static let pmset = "/usr/bin/pmset"
    static let sudo = "/usr/bin/sudo"
    static let sudoersFile = "/etc/sudoers.d/lid-awake"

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

    /// Whether the one-time sudoers drop-in exists. Only a file-existence check — never runs sudo.
    static var sudoersInstalled: Bool { FileManager.default.fileExists(atPath: sudoersFile) }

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
        let cmd = "\(pmset) -a disablesleep \(on ? "1" : "0")"
        let prompt = L.adminPrompt(on: on).replacingOccurrences(of: "\"", with: "'")
        let source = "do shell script \"\(cmd)\" with prompt \"\(prompt)\" with administrator privileges"
        var errorInfo: NSDictionary?
        guard let script = NSAppleScript(source: source) else { throw .failed("NSAppleScript init failed") }
        script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            if (errorInfo[NSAppleScript.errorNumber] as? Int) == -128 { throw .cancelled }
            throw .failed((errorInfo[NSAppleScript.errorMessage] as? String) ?? "\(errorInfo)")
        }
    }

    static func installCommand(appPath: String) -> String {
        "sh '\(appPath)/Contents/Resources/install-sudoers.sh'"
    }
}
