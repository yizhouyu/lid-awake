import AppKit
import LidAwakeCore
import ServiceManagement
import UserNotifications

@MainActor
final class StatusController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    private let stateLine = InfoLine()
    private let toggleItem = NSMenuItem()
    private let powerLine = InfoLine()
    private let warningLine = InfoLine()
    private let autoOffItem = NSMenuItem()
    private let lastAutoOffLine = InfoLine()
    private let loginItem = NSMenuItem()
    private let sudoersLine = InfoLine()
    private let copyCommandItem = NSMenuItem()

    private var state: SleepState = .unknown
    private var battery = BatteryInfo(source: .unknown, percent: nil, status: nil)
    private var timer: Timer?
    private var lastAutoOffAttempt: Date?

    private let defaults = UserDefaults.standard
    private let autoOffKey = "autoOffLowBattery"
    private let lastAutoOffKey = "lastAutoOff"            // "HH:mm|percent"
    private let notifAskedKey = "notificationsRequested"

    private var autoOffEnabled: Bool {
        get { defaults.object(forKey: autoOffKey) as? Bool ?? true }   // default ON
        set { defaults.set(newValue, forKey: autoOffKey) }
    }

    override init() {
        super.init()
        buildMenu()
        refresh()
        // Re-read the real setting every 3 s, on wake, and whenever the menu opens.
        let t = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .common)
        timer = t
        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            ws.addObserver(self, selector: #selector(onWake), name: name, object: nil)
        }
    }

    @objc private func onWake() { refresh() }

    // MARK: Menu

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        toggleItem.target = self
        toggleItem.action = #selector(toggle)
        autoOffItem.target = self
        autoOffItem.action = #selector(toggleAutoOff)
        autoOffItem.title = L.autoOff(SafetyPolicy.defaultThreshold)
        loginItem.target = self
        loginItem.action = #selector(toggleLogin)
        copyCommandItem.title = L.copyInstallCommand
        copyCommandItem.target = self
        copyCommandItem.action = #selector(copyInstallCommand)

        let quitNote = InfoLine()
        quitNote.set(L.quitNote, color: .secondaryLabelColor, size: 12)
        let quit = NSMenuItem(title: L.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        for i in [stateLine, toggleItem, .separator(),
                  powerLine, warningLine, autoOffItem, lastAutoOffLine, .separator(),
                  loginItem, sudoersLine, copyCommandItem, .separator(),
                  quitNote, quit] {
            menu.addItem(i)
        }
        item.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
        renderLoginItem()
    }

    // MARK: Refresh (always from pmset)

    func refresh() {
        state = Power.readState()
        battery = Power.readBattery()
        applySafety()
        render()
    }

    private func render() {
        guard let button = item.button else { return }
        switch state {
        case .on:
            button.image = Icons.onPill(text: L.barOn)
            button.title = ""
            button.toolTip = L.tooltipOn
            button.setAccessibilityLabel(L.tooltipOn)
            stateLine.set(L.stateOn, color: Icons.onColor, weight: .bold)
            toggleItem.title = L.turnOff
            toggleItem.isEnabled = true
        case .off:
            button.image = Icons.offImage()
            button.title = ""
            button.toolTip = L.tooltipOff
            button.setAccessibilityLabel(L.tooltipOff)
            stateLine.set(L.stateOff, color: .labelColor, weight: .bold)
            toggleItem.title = L.turnOn
            toggleItem.isEnabled = true
        case .unknown:
            button.image = Icons.unknownImage()
            button.imagePosition = .imageLeading
            button.title = " " + L.barUnknown
            button.toolTip = L.tooltipUnknown
            button.setAccessibilityLabel(L.tooltipUnknown)
            stateLine.set(L.stateUnknown, color: .systemRed, weight: .bold)
            toggleItem.title = L.turnOff        // the safe direction
            toggleItem.isEnabled = true
        }

        powerLine.set(L.power(battery), color: .labelColor)
        warningLine.set(L.onBatteryWarning, color: .systemRed, weight: .bold)
        warningLine.isHidden = !(state == .on && battery.source == .battery)
        autoOffItem.state = autoOffEnabled ? .on : .off

        if let s = defaults.string(forKey: lastAutoOffKey), let bar = s.firstIndex(of: "|"), let p = Int(s[s.index(after: bar)...]) {
            lastAutoOffLine.set(L.lastAutoOff(String(s[..<bar]), p), color: .secondaryLabelColor, size: 12)
            lastAutoOffLine.isHidden = false
        } else {
            lastAutoOffLine.isHidden = true
        }

        let installed = Power.sudoersInstalled
        sudoersLine.set(installed ? L.sudoersInstalled : L.sudoersMissing, color: .secondaryLabelColor, size: 12)
        copyCommandItem.isHidden = installed
    }

    // Login-item status is an XPC round trip to the Background Task Management
    // daemons, so read it only when the menu opens or after toggling — not on the
    // 3 s timer (that logged ~30k BTM lines a day for nothing).
    private func renderLoginItem() {
        switch SMAppService.mainApp.status {
        case .enabled: loginItem.title = L.openAtLogin; loginItem.state = .on
        case .requiresApproval: loginItem.title = L.openAtLoginNeedsApproval; loginItem.state = .mixed
        default: loginItem.title = L.openAtLogin; loginItem.state = .off
        }
    }

    // MARK: Actions

    @objc private func toggle() {
        let wantOn = (state != .on && state != .unknown)
        if wantOn { requestNotificationPermissionOnce() }   // owner is present now; never ask unattended
        if !Power.setWithoutPrompt(wantOn) {
            do {
                try Power.setWithAdminPrompt(wantOn)
            } catch .cancelled {
                // user cancelled — nothing changed
            } catch {
                guard case .failed(let detail) = error else { return }
                let a = NSAlert()
                a.messageText = L.toggleFailedTitle
                a.informativeText = L.toggleFailedBody(detail)
                a.runModal()
            }
        }
        lastAutoOffAttempt = nil
        refresh()
    }

    @objc private func toggleAutoOff() {
        autoOffEnabled.toggle()
        render()
    }

    @objc private func toggleLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled || svc.status == .requiresApproval {
                try svc.unregister()
            } else {
                try svc.register()
            }
        } catch {
            let a = NSAlert(error: error)
            a.runModal()
        }
        if svc.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        renderLoginItem()
    }

    @objc private func copyInstallCommand() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(Power.installCommand(appPath: Bundle.main.bundlePath), forType: .string)
    }

    // MARK: Low-battery safety

    private func applySafety() {
        guard autoOffEnabled, SafetyPolicy.shouldAutoTurnOff(state: state, battery: battery) else { return }
        // At most one attempt per minute; never show a password prompt here (nobody may be around).
        if let last = lastAutoOffAttempt, Date().timeIntervalSince(last) < 60 { return }
        lastAutoOffAttempt = Date()
        let pct = battery.percent ?? 0
        if Power.setWithoutPrompt(false) {
            state = Power.readState()
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            defaults.set("\(f.string(from: Date()))|\(pct)", forKey: lastAutoOffKey)
            notify(L.notifAutoOffTitle(pct), L.notifAutoOffBody)
        } else {
            notify(L.notifAutoOffFailedTitle(pct), L.notifAutoOffFailedBody)
        }
    }

    private func requestNotificationPermissionOnce() {
        guard !defaults.bool(forKey: notifAskedKey) else { return }
        defaults.set(true, forKey: notifAskedKey)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func notify(_ title: String, _ body: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    // MARK: Debug helper for screenshots

    func openMenu() { item.button?.performClick(nil) }
}

/// A non-clickable menu line drawn as a label, so it stays fully legible (disabled items are greyed out).
@MainActor
final class InfoLine: NSMenuItem {
    private var label: NSTextField!
    private var host: NSView!

    init() {
        super.init(title: "", action: nil, keyEquivalent: "")
        label = NSTextField(labelWithString: "")
        host = NSView()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byClipping
        host.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(lessThanOrEqualTo: host.trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: host.centerYAnchor),
        ])
        view = host
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func set(_ text: String, color: NSColor, weight: NSFont.Weight = .regular, size: CGFloat = 13) {
        title = text   // keeps the item accessible / searchable
        label.stringValue = text
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        let fit = label.fittingSize
        host.frame = NSRect(x: 0, y: 0, width: ceil(fit.width) + 36, height: max(22, ceil(fit.height) + 6))
    }
}
