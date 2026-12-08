import AppKit
import ShutAwakeCore
import ServiceManagement
import UserNotifications

@MainActor
final class StatusController: NSObject, NSMenuDelegate, UNUserNotificationCenterDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    private let stateLine = InfoLine()
    private let toggleItem = NSMenuItem()
    private let setupNudgeItem = NSMenuItem()   // "⚠️ Asks for your password each time — Set up once…"
    private let setupNudgeNote = InfoLine()
    private let powerLine = InfoLine()
    private let warningLine = InfoLine()
    private let autoOffItem = NSMenuItem()
    private let awayWarnItem = NSMenuItem()
    private let lastAutoOffLine = InfoLine()
    private let loginItem = NSMenuItem()
    private let sudoersLine = InfoLine()
    private let setupSudoersItem = NSMenuItem()
    private let removeSudoersItem = NSMenuItem()

    private var state: SleepState = .unknown
    private var battery = BatteryInfo(source: .unknown, percent: nil, status: nil)
    private var timer: Timer?
    private var lastAutoOffAttempt: Date?
    private var awayWarning = AwayWarning()
    private var screenLocked = false
    private var awayNotificationShown = false   // so the 3 s refresh doesn't call usernoted for nothing
    private let speaker = Speaker()

    private let defaults = UserDefaults.standard
    private let autoOffKey = "autoOffLowBattery"
    private let lastAutoOffKey = "lastAutoOff"            // "HH:mm|percent"
    private let notifAskedKey = "notificationsRequested"
    private let awayWarnKey = "warnOnLockWhileOn"
    private let offerDeclinesKey = "setupOfferDeclines"
    private let offerTogglesKey = "setupOfferPasswordToggles"

    // The "still ON" warning shown when the screen locks or the display sleeps.
    nonisolated private static let awayNotificationID = "away-warning"
    nonisolated private static let awayCategory = "AWAY_WARNING"
    nonisolated private static let actionTurnOff = "TURN_OFF"
    nonisolated private static let actionKeepOn = "KEEP_ON"

    private var autoOffEnabled: Bool {
        get { defaults.object(forKey: autoOffKey) as? Bool ?? true }   // default ON
        set { defaults.set(newValue, forKey: autoOffKey) }
    }

    /// When to offer the one-time setup on a password toggle (see SetupOffer).
    private var setupOffer: SetupOffer {
        get { SetupOffer(declines: defaults.integer(forKey: offerDeclinesKey), passwordToggles: defaults.integer(forKey: offerTogglesKey)) }
        set {
            defaults.set(newValue.declines, forKey: offerDeclinesKey)
            defaults.set(newValue.passwordToggles, forKey: offerTogglesKey)
        }
    }

    private var awayWarnEnabled: Bool {
        get { defaults.object(forKey: awayWarnKey) as? Bool ?? true }  // default ON
        set { defaults.set(newValue, forKey: awayWarnKey) }
    }

    override init() {
        super.init()
        let upgraded = migrateLegacyDefaults()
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
        setUpAwayWarning()
        // macOS treats the renamed app as new for notifications: ask once now, while the owner is
        // installing the update, instead of waiting for the next time they turn it ON.
        if upgraded && awayWarnEnabled { requestNotificationPermissionOnce() }
    }

    @objc private func onWake() { refresh() }

    // MARK: Upgrade from LidAwake (the app's old name)

    nonisolated static let legacyBundleID = "io.github.yizhouyu.lid-awake"
    private let migratedKey = "migratedFromLidAwake"

    /// Copies the menu settings saved under the old bundle id, once. The ON/OFF state itself lives in
    /// pmset, so it carries over by itself. "notificationsRequested" is not copied: notification
    /// permission is per app, so the renamed app has to ask again. Returns true on that first launch.
    private func migrateLegacyDefaults() -> Bool {
        guard !defaults.bool(forKey: migratedKey),
              let old = UserDefaults(suiteName: Self.legacyBundleID),
              let saved = old.persistentDomain(forName: Self.legacyBundleID), !saved.isEmpty else { return false }
        for key in [autoOffKey, lastAutoOffKey, awayWarnKey] where defaults.object(forKey: key) == nil {
            if let v = saved[key] { defaults.set(v, forKey: key) }
        }
        defaults.set(true, forKey: migratedKey)
        NSLog("ShutAwake: copied settings from LidAwake")
        return true
    }

    // MARK: "Still ON" warning on lock / display sleep
    //
    // macOS gives no way to stop or delay a lock or a user-requested sleep: apps only hear about
    // them afterwards. So the warning is a notification (with a "Turn Off" button) plus a voice
    // saying "The laptop will stay awake. ShutAwake is still on.", given the moment the screen locks
    // or the display goes dark — the notification is on the lock screen and still in Notification Center after unlocking.

    private func setUpAwayWarning() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let turnOff = UNNotificationAction(identifier: Self.actionTurnOff, title: L.awayActionTurnOff, options: [.foreground])
        let keepOn = UNNotificationAction(identifier: Self.actionKeepOn, title: L.awayActionKeepOn, options: [])
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.awayCategory, actions: [turnOff, keepOn],
                                                                 intentIdentifiers: [], options: [])])

        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(onScreenLocked), name: .init("com.apple.screenIsLocked"), object: nil)
        dnc.addObserver(self, selector: #selector(onScreenUnlocked), name: .init("com.apple.screenIsUnlocked"), object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(onStepAway), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(onStepAway), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        ws.addObserver(self, selector: #selector(onScreensWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        ws.addObserver(self, selector: #selector(onScreenUnlocked), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
    }

    @objc private func onScreenLocked() {
        screenLocked = true
        onStepAway()
    }

    @objc private func onScreenUnlocked() {
        screenLocked = false
        awayWarning.cameBack()
    }

    @objc private func onScreensWoke() {
        // Lid opened / display woke without a lock in between: the owner is back.
        // While locked, wait for the unlock instead, so the lock screen dimming again doesn't warn twice.
        if !screenLocked { awayWarning.cameBack() }
    }

    @objc private func onStepAway() {
        state = Power.readState()          // fresh, never cached
        let warn = awayWarning.steppedAway(state: state, enabled: awayWarnEnabled)
        // Speak before anything else: the lid is already closing, so every millisecond counts.
        if warn { speaker.speakWarning() } // "The laptop will stay awake. ShutAwake is still on."
        battery = Power.readBattery()
        render()
        guard warn else { return }
        NSLog("ShutAwake: still ON while stepping away — warning")
        let c = UNMutableNotificationContent()
        c.title = L.awayTitle
        c.body = L.awayBody(battery)
        c.categoryIdentifier = Self.awayCategory
        // Same identifier every time: a new warning replaces the old one instead of piling up.
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.awayNotificationID, content: c, trigger: nil))
        awayNotificationShown = true
    }

    private func clearAwayNotification() {
        guard awayNotificationShown else { return }
        awayNotificationShown = false
        let c = UNUserNotificationCenter.current()
        c.removeDeliveredNotifications(withIdentifiers: [Self.awayNotificationID])
        c.removePendingNotificationRequests(withIdentifiers: [Self.awayNotificationID])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        let category = response.notification.request.content.categoryIdentifier
        completionHandler()
        guard category == Self.awayCategory else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                switch action {
                case Self.actionTurnOff: self.turnOffFromWarning()
                case UNNotificationDefaultActionIdentifier: self.openMenu()   // clicked the banner itself
                default: break                                                // Keep On / dismissed
                }
            }
        }
    }

    private func turnOffFromWarning() {
        refresh()
        guard state != .off else { return }   // already off; render() cleared the warning
        set(on: false)
    }

    // MARK: Menu

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        toggleItem.target = self
        toggleItem.action = #selector(toggle)
        autoOffItem.target = self
        autoOffItem.action = #selector(toggleAutoOff)
        autoOffItem.title = L.autoOff(SafetyPolicy.defaultThreshold)
        awayWarnItem.target = self
        awayWarnItem.action = #selector(toggleAwayWarn)
        awayWarnItem.title = L.warnOnAway
        loginItem.target = self
        loginItem.action = #selector(toggleLogin)
        setupNudgeItem.title = L.setupNudge
        setupNudgeItem.target = self
        setupNudgeItem.action = #selector(setUpSudoers)
        setupNudgeNote.set(L.setupNudgeNote, color: .secondaryLabelColor, size: 12)
        setupSudoersItem.title = L.setupSudoers
        setupSudoersItem.target = self
        setupSudoersItem.action = #selector(setUpSudoers)
        removeSudoersItem.title = L.removeSudoers
        removeSudoersItem.target = self
        removeSudoersItem.action = #selector(removeSudoers)

        let quitNote = InfoLine()
        quitNote.set(L.quitNote, color: .secondaryLabelColor, size: 12)
        let quit = NSMenuItem(title: L.quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        for i in [stateLine, toggleItem, setupNudgeItem, setupNudgeNote, .separator(),
                  powerLine, warningLine, autoOffItem, lastAutoOffLine, awayWarnItem, .separator(),
                  loginItem, sudoersLine, setupSudoersItem, removeSudoersItem, .separator(),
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
        awayWarnItem.state = awayWarnEnabled ? .on : .off
        if state == .off { clearAwayNotification() }

        if let s = defaults.string(forKey: lastAutoOffKey), let bar = s.firstIndex(of: "|"), let p = Int(s[s.index(after: bar)...]) {
            lastAutoOffLine.set(L.lastAutoOff(String(s[..<bar]), p), color: .secondaryLabelColor, size: 12)
            lastAutoOffLine.isHidden = false
        } else {
            lastAutoOffLine.isHidden = true
        }

        let installed = Power.sudoersInstalled
        sudoersLine.set(installed ? L.sudoersInstalled : L.sudoersMissing, color: .secondaryLabelColor, size: 12)
        setupSudoersItem.isHidden = installed
        setupNudgeItem.isHidden = installed
        setupNudgeNote.isHidden = installed
        removeSudoersItem.isHidden = !installed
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
        set(on: state != .on && state != .unknown)
    }

    /// Changes the setting on an explicit user action (menu click or the warning's button):
    /// password-free rule first, then the admin password dialog. While the rule is missing, a toggle
    /// first offers the one-time setup ("Set up" does both with one password prompt).
    private func set(on wantOn: Bool) {
        if wantOn { requestNotificationPermissionOnce() }   // owner is present now; never ask unattended
        if !Power.setWithoutPrompt(wantOn) {
            let missing = !Power.sudoersInstalled
            if missing && Sudoers.isSafeUserName(NSUserName()) && setupOffer.shouldOffer(ruleInstalled: false) {
                if askToSetUp() {
                    setAndInstall(wantOn)
                    lastAutoOffAttempt = nil
                    refresh()
                    return
                }
                setupOffer.declined()
            }
            if setWithPassword(wantOn) && missing { setupOffer.toggledWithPassword() }
        }
        lastAutoOffAttempt = nil
        refresh()
    }

    /// The admin password dialog for this one toggle. True unless cancelled or failed.
    private func setWithPassword(_ wantOn: Bool) -> Bool {
        do {
            try Power.setWithAdminPrompt(wantOn)
            return true
        } catch .cancelled {
            return false   // user cancelled — nothing changed
        } catch {
            if case .failed(let detail) = error { alert(L.toggleFailedTitle, L.toggleFailedBody(detail)) }
            return false
        }
    }

    /// "Enter your password once so ShutAwake can turn on and off without asking again…"
    /// True = "Set up (recommended)", false = "Just this once".
    private func askToSetUp() -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = L.offerTitle
        a.informativeText = L.offerBody
        a.addButton(withTitle: L.offerSetUp)                           // default (Return)
        a.addButton(withTitle: L.offerJustOnce).keyEquivalent = "\u{1b}" // Esc
        return a.runModal() == .alertFirstButtonReturn
    }

    /// Toggle + install the rule in one root script: one password prompt.
    private func setAndInstall(_ wantOn: Bool) {
        do {
            try Power.setAndInstallSudoersWithAdminPrompt(wantOn)
        } catch .cancelled {
            return   // nothing changed; the next toggle offers again
        } catch {
            // The toggle runs first, so it may have happened anyway; the menu bar shows the real state.
            if case .failed(let detail) = error { alert(L.setupFailedTitle, detail) }
            return
        }
        if !Power.sudoersWorks { alert(L.setupDoneTitle, L.setupUnverifiedBody) }
    }

    @objc private func toggleAutoOff() {
        autoOffEnabled.toggle()
        render()
    }

    @objc private func toggleAwayWarn() {
        awayWarnEnabled.toggle()
        if awayWarnEnabled { requestNotificationPermissionOnce() }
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

    /// One admin password prompt, then toggling (and the low-battery auto turn-off) never asks again.
    @objc private func setUpSudoers() {
        do {
            try Power.installSudoersWithAdminPrompt()
        } catch .cancelled {
            return
        } catch {
            guard case .failed(let detail) = error else { return }
            alert(L.setupFailedTitle, detail)
            render()
            return
        }
        render()
        alert(L.setupDoneTitle, Power.sudoersWorks ? L.setupDoneBody : L.setupUnverifiedBody)
    }

    @objc private func removeSudoers() {
        do {
            try Power.removeSudoersWithAdminPrompt()
        } catch .cancelled {
            return
        } catch {
            guard case .failed(let detail) = error else { return }
            alert(L.removeFailedTitle, detail)
        }
        render()
    }

    private func alert(_ title: String, _ body: String) {
        NSApp.activate(ignoringOtherApps: true)   // a menu bar app's alert would otherwise open behind other windows
        let a = NSAlert()
        a.messageText = title
        a.informativeText = body
        a.runModal()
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

    // NSMenuItem's init isn't main-actor isolated, so neither is this one: the label view is built
    // on the first set(_:), which is (the menu is only touched on the main thread).
    init() {
        super.init(title: "", action: nil, keyEquivalent: "")
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func buildIfNeeded() {
        guard label == nil else { return }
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

    func set(_ text: String, color: NSColor, weight: NSFont.Weight = .regular, size: CGFloat = 13) {
        buildIfNeeded()
        title = text   // keeps the item accessible / searchable
        label.stringValue = text
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        let fit = label.fittingSize
        host.frame = NSRect(x: 0, y: 0, width: ceil(fit.width) + 36, height: max(22, ceil(fit.height) + 6))
    }
}
