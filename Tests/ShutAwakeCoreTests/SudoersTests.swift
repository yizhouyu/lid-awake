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
