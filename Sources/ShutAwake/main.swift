import AppKit
import ServiceManagement

// Command-line helpers used by scripts/build.sh, the upgrade script and README screenshots. They never touch pmset settings.
//   ShutAwake --render-preview <dir>   menu bar item previews (light/dark, ON/OFF) as PNG
//   ShutAwake --write-iconset <dir>    app icon PNGs for iconutil
//   ShutAwake --open-menu-after <sec>  normal launch, then pops the menu open (for screenshots)
//   ShutAwake --lang zh|en             force the UI language (default: system)
//   ShutAwake --appearance dark|light  force the app's own appearance (menu only; the menu bar follows the system)
//   ShutAwake --login-item status|register|unregister
//                                      Open at Login for this bundle, then exit; prints the status before
//                                      the change (used by scripts/upgrade-from-lidawake.sh)
let args = CommandLine.arguments

func arg(after flag: String) -> String? {
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    return args[i + 1]
}

if let dir = arg(after: "--render-preview") {
    MainActor.assumeIsolated {
        _ = NSApplication.shared
        do { try Icons.renderPreviews(to: URL(fileURLWithPath: dir)) } catch { print(error); exit(1) }
    }
    exit(0)
}
if let dir = arg(after: "--write-iconset") {
    MainActor.assumeIsolated {
        _ = NSApplication.shared
        do { try Icons.writeIconset(to: URL(fileURLWithPath: dir)) } catch { print(error); exit(1) }
    }
    exit(0)
}

if let action = arg(after: "--login-item") {
    let svc = SMAppService.mainApp
    let before: String
    switch svc.status {
    case .enabled: before = "enabled"
    case .requiresApproval: before = "requiresApproval"
    case .notRegistered: before = "notRegistered"
    case .notFound: before = "notFound"
    @unknown default: before = "unknown"
    }
    print(before)
    do {
        switch action {
        case "status": break
        case "register": if svc.status != .enabled { try svc.register() }
        case "unregister": if svc.status == .enabled || svc.status == .requiresApproval { try svc.unregister() }
        default: FileHandle.standardError.write(Data("unknown --login-item action \(action)\n".utf8)); exit(2)
        }
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(1)
    }
    exit(0)
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: StatusController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        switch arg(after: "--appearance") {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }
        let c = StatusController()
        controller = c
        if let s = arg(after: "--open-menu-after"), let sec = Double(s) {
            DispatchQueue.main.asyncAfter(deadline: .now() + sec) { c.openMenu() }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
