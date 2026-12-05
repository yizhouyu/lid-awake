import AppKit

// Command-line helpers used by scripts/build.sh and for README screenshots. They never touch pmset settings.
//   LidAwake --render-preview <dir>   menu bar item previews (light/dark, ON/OFF) as PNG
//   LidAwake --write-iconset <dir>    app icon PNGs for iconutil
//   LidAwake --open-menu-after <sec>  normal launch, then pops the menu open (for screenshots)
//   LidAwake --lang zh|en             force the UI language (default: system)
//   LidAwake --appearance dark|light  force the app's own appearance (menu only; the menu bar follows the system)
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
