import Foundation
import Testing
@testable import ShutAwakeCore

private func run(_ path: String, _ args: [String]) throws -> (status: Int32, output: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    try p.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

@Suite struct SudoersTests {
    @Test func userNames() {
        for ok in ["alice", "john.appleseed", "a_b-c", "user1"] { #expect(Sudoers.isSafeUserName(ok), "\(ok)") }
        for bad in ["", "-rf", "a b", "a'b", "a\"b", "a;b", "a$b", "ALL,root", "a\nb", "用户", String(repeating: "a", count: 65)] {
            #expect(!Sudoers.isSafeUserName(bad), "\(bad)")
            #expect(Sudoers.installScript(user: bad) == nil)
        }
    }

    @Test func ruleAllowsOnlyTheTwoPmsetCommands() {
        let rule = Sudoers.ruleLines(user: "alice").filter { !$0.hasPrefix("#") }
        #expect(rule == ["alice ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"])
    }

    /// The same rule line as scripts/install-sudoers.sh writes from Terminal.
    @Test func matchesTheTerminalScript() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let script = try String(contentsOf: root.appendingPathComponent("scripts/install-sudoers.sh"), encoding: .utf8)
        let rule = Sudoers.ruleLines(user: "$USER_NAME").last!
        #expect(script.contains("\n" + rule + "\n"))
    }

    @Test func ruleParsesWithVisudo() throws {
        let f = FileManager.default.temporaryDirectory.appendingPathComponent("shut-awake-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: f) }
        try (Sudoers.ruleLines(user: NSUserName()).joined(separator: "\n") + "\n").write(to: f, atomically: true, encoding: .utf8)
        let r = try run("/usr/sbin/visudo", ["-cf", f.path])
        #expect(r.status == 0, "\(r.output)")
    }

    @Test func installScriptChecksBeforeAndAfterInstalling() throws {
        let s = try #require(Sudoers.installScript(user: "alice"))
        let check = s.range(of: "visudo -cf")!.lowerBound
        let install = s.range(of: "/usr/bin/install -m 0440 -o root -g wheel")!.lowerBound
        let recheck = s.range(of: "visudo -c >")!.lowerBound
        let dropLegacy = s.range(of: "/bin/rm -f /etc/sudoers.d/lid-awake")!.lowerBound
        #expect(check < install && install < recheck && recheck < dropLegacy)
        #expect(s.hasPrefix("set -eu\n"))
        // Valid /bin/sh syntax.
        let r = try run("/bin/sh", ["-n", "-c", s])
        #expect(r.status == 0, "\(r.output)")
    }

    /// The printf line writes exactly the rule lines (run it as a normal user into a temp file).
    @Test func printfLineWritesTheRule() throws {
        let s = try #require(Sudoers.installScript(user: "alice"))
        let line = try #require(s.split(separator: "\n").first { $0.hasPrefix("/usr/bin/printf") })
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("shut-awake-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: out) }
        let r = try run("/bin/sh", ["-c", "T='\(out.path)'; " + line])
        #expect(r.status == 0, "\(r.output)")
        #expect(try String(contentsOf: out, encoding: .utf8) == Sudoers.ruleLines(user: "alice").joined(separator: "\n") + "\n")
    }

    @Test func appleScriptQuoting() {
        #expect(Sudoers.appleScriptString(#"a "b" \n"#) == #""a \"b\" \\n""#)
    }
}

/// Runs the root scripts for real, as a normal user, in a temp directory ("dry run"): /etc/sudoers.d
/// becomes a temp folder, pmset becomes a recorder, the root:wheel owner is dropped, and the final
/// whole-configuration `visudo -c` (needs root to read /etc/sudoers) checks just the installed file.
/// Every substitution must match, so a change to the script can't silently skip one.
@Suite struct SudoersScriptDryRunTests {
    struct Sandbox {
        let dir: URL
        var sudoersDir: URL { dir.appendingPathComponent("sudoers.d") }
        var file: URL { sudoersDir.appendingPathComponent("shut-awake") }
        var legacy: URL { sudoersDir.appendingPathComponent("lid-awake") }
        var pmsetLog: URL { dir.appendingPathComponent("pmset.log") }
        var pmset: URL { dir.appendingPathComponent("fake-pmset") }

        init() throws {
            dir = FileManager.default.temporaryDirectory.appendingPathComponent("shut-awake-dry-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try "#!/bin/sh\necho \"$*\" >> '\(dir.path)/pmset.log'\n".write(to: pmset, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pmset.path)
        }

        func cleanUp() { try? FileManager.default.removeItem(at: dir) }

        /// Rewrites a root script to act on this sandbox. `extra` applies further (must-match) replacements afterwards.
        func rewrite(_ script: String, _ extra: [(String, String)] = []) throws -> String {
            // The printf line writes the rule itself, which must stay byte-for-byte the real one.
            let lines = script.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            let keep = { (l: String) in l.hasPrefix("/usr/bin/printf") }
            var s = lines.map { keep($0) ? "" : $0 }.joined(separator: "\n")
            let subs: [(String, String)] = [
                ("/usr/bin/pmset", pmset.path),
                (" -o root -g wheel", ""),
                ("/usr/sbin/visudo -c >", "/usr/sbin/visudo -cf \(file.path) >"),
                (Sudoers.directory, sudoersDir.path),
            ] + extra
            for (from, to) in subs {
                guard s.contains(from) else { throw ScriptChanged("script no longer contains \(from)") }
                s = s.replacingOccurrences(of: from, with: to)
            }
            var out = s.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            for (i, l) in lines.enumerated() where keep(l) { out[i] = l }
            return out.joined(separator: "\n")
        }

        var pmsetCalls: [String] {
            ((try? String(contentsOf: pmsetLog, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        }
        var installed: String? { try? String(contentsOf: file, encoding: .utf8) }
    }

    struct ScriptChanged: Error, CustomStringConvertible { let description: String; init(_ d: String) { description = d } }

    private let user = NSUserName()
    private var rule: String { Sudoers.ruleLines(user: user).joined(separator: "\n") + "\n" }

    @Test(arguments: [true, false])
    func setAndInstallTogglesAndInstallsTheCheckedRule(on: Bool) throws {
        let sb = try Sandbox()
        defer { sb.cleanUp() }
        try FileManager.default.createDirectory(at: sb.sudoersDir, withIntermediateDirectories: true)
        try "old rule\n".write(to: sb.legacy, atomically: true, encoding: .utf8)

        let script = try #require(Sudoers.setAndInstallScript(user: user, on: on))
        let r = try run("/bin/sh", ["-c", try sb.rewrite(script)])
        #expect(r.status == 0, "\(r.output)")
        #expect(sb.pmsetCalls == ["-a disablesleep \(on ? 1 : 0)"])
        #expect(sb.installed == rule)
        let mode = try FileManager.default.attributesOfItem(atPath: sb.file.path)[.posixPermissions] as? Int
        #expect(mode == 0o440)
        #expect(!FileManager.default.fileExists(atPath: sb.legacy.path))   // old-name copy dropped
    }

    @Test func installAloneDoesNotToggle() throws {
        let sb = try Sandbox()
        defer { sb.cleanUp() }
        let script = try #require(Sudoers.installScript(user: user))
        #expect(!script.split(separator: "\n").contains { $0.hasPrefix("/usr/bin/pmset") })
        let rewritten = try sb.rewrite(script + "\n/usr/bin/pmset -g >/dev/null")   // only so the pmset substitution matches
        let r = try run("/bin/sh", ["-c", rewritten])
        #expect(r.status == 0, "\(r.output)")
        #expect(sb.installed == rule)
        #expect(sb.pmsetCalls == ["-g"])
    }

    /// The new rule fails `visudo -cf`: still toggled (what the owner clicked), nothing installed, the old rule kept.
    @Test func badRuleIsNeverInstalled() throws {
        let sb = try Sandbox()
        defer { sb.cleanUp() }
        try FileManager.default.createDirectory(at: sb.sudoersDir, withIntermediateDirectories: true)
        try "old rule\n".write(to: sb.legacy, atomically: true, encoding: .utf8)
        let script = try #require(Sudoers.setAndInstallScript(user: user, on: true))
        let r = try run("/bin/sh", ["-c", try sb.rewrite(script, [(#"/usr/sbin/visudo -cf "$T""#, "/usr/bin/false")])])
        #expect(r.status != 0)
        #expect(sb.pmsetCalls == ["-a disablesleep 1"])
        #expect(sb.installed == nil)
        #expect(FileManager.default.fileExists(atPath: sb.legacy.path))
    }

    /// The whole-configuration check fails after installing: the new file is removed again, the old rule kept.
    @Test func failedFinalCheckRollsBack() throws {
        let sb = try Sandbox()
        defer { sb.cleanUp() }
        try FileManager.default.createDirectory(at: sb.sudoersDir, withIntermediateDirectories: true)
        try "old rule\n".write(to: sb.legacy, atomically: true, encoding: .utf8)
        let script = try #require(Sudoers.setAndInstallScript(user: user, on: false))
        let r = try run("/bin/sh", ["-c", try sb.rewrite(script, [("/usr/sbin/visudo -cf \(sb.file.path) >", "/usr/bin/false >")])])
        #expect(r.status == 1)
        #expect(r.output.contains("removed again"))
        #expect(sb.pmsetCalls == ["-a disablesleep 0"])
        #expect(sb.installed == nil)
        #expect(FileManager.default.fileExists(atPath: sb.legacy.path))
    }

    @Test func toggleComesFirstAndIsTheOnlyPmsetCommand() throws {
        for on in [true, false] {
            let s = try #require(Sudoers.setAndInstallScript(user: "alice", on: on))
            let lines = s.split(separator: "\n").map(String.init)
            #expect(Array(lines.prefix(2)) == ["set -eu", "/usr/bin/pmset -a disablesleep \(on ? 1 : 0)"])
            #expect(lines.filter { $0.contains("pmset") && !$0.hasPrefix("/usr/bin/printf") }.count == 1)
            #expect(s.hasSuffix(try #require(Sudoers.installScript(user: "alice")).dropFirst("set -eu\n".count)))
        }
        #expect(Sudoers.setAndInstallScript(user: "a;b", on: true) == nil)
    }
}
