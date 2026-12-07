import Foundation

/// What `pmset -g` says about lid-closed sleep.
public enum SleepState: Equatable, Sendable {
    /// `SleepDisabled 1` — the Mac keeps running with the lid closed.
    case on
    /// `SleepDisabled 0`, or the line is absent (pmset omits it when it is 0).
    case off
    /// pmset could not be run / produced nothing usable. Never guess.
    case unknown
}

public enum PowerSource: Equatable, Sendable {
    case ac
    case battery
    case ups
    case unknown
}

public struct BatteryInfo: Equatable, Sendable {
    public var source: PowerSource
    /// nil on Macs without an internal battery.
    public var percent: Int?
    /// The status word after the percentage, e.g. "charging", "discharging", "charged", "AC attached".
    public var status: String?

    public init(source: PowerSource, percent: Int?, status: String?) {
        self.source = source
        self.percent = percent
        self.status = status
    }
}

public enum PmsetParser {
    /// Parses `pmset -g` output.
    ///
    /// The relevant line looks like ` SleepDisabled\t\t1`. pmset omits it entirely
    /// when the value is 0, so a successful run without the line means OFF.
    /// Empty output (pmset failed) is `.unknown`.
    public static func sleepState(fromPmsetG output: String) -> SleepState {
        let lines = output.split(whereSeparator: \.isNewline)
        guard !lines.isEmpty else { return .unknown }
        for raw in lines {
            let fields = raw.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard fields.count >= 2, fields[0] == "SleepDisabled" else { continue }
            switch fields[1] {
            case "1": return .on
            case "0": return .off
            default: return .unknown
            }
        }
        // pmset -g always prints a settings header; if we did not even get that,
        // the output is not what we expect — refuse to claim OFF.
        let looksLikePmset = lines.contains { $0.contains("Currently in use") || $0.contains("System-wide power settings") }
        return looksLikePmset ? .off : .unknown
    }

    /// Parses `pmset -g batt` output, e.g.
    ///
    ///     Now drawing from 'Battery Power'
    ///      -InternalBattery-0 (id=1234)	63%; discharging; 4:12 remaining present: true
    public static func battery(fromPmsetBatt output: String) -> BatteryInfo {
        var info = BatteryInfo(source: .unknown, percent: nil, status: nil)
        for raw in output.split(whereSeparator: \.isNewline) {
            let line = String(raw)
            if line.hasPrefix("Now drawing from") {
                if line.contains("'AC Power'") { info.source = .ac }
                else if line.contains("'Battery Power'") { info.source = .battery }
                else if line.contains("'UPS Power'") { info.source = .ups }
            } else if line.contains("InternalBattery"), info.percent == nil {
                // Take the text after the "(id=…)" part, then "63%; discharging; …".
                let afterID = line.range(of: ")").map { String(line[$0.upperBound...]) } ?? line
                let parts = afterID.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
                if let first = parts.first, first.hasSuffix("%"), let n = Int(first.dropLast()) {
                    info.percent = n
                }
                if parts.count >= 2 { info.status = parts[1] }
            }
        }
        return info
    }
}

/// The low-battery safety rule, kept here so it is unit-tested.
public enum SafetyPolicy {
    public static let defaultThreshold = 20

    /// True when ShutAwake (disablesleep) is ON, the Mac runs on battery, and the charge is below the threshold.
    public static func shouldAutoTurnOff(state: SleepState, battery: BatteryInfo, threshold: Int = defaultThreshold) -> Bool {
        guard state == .on, battery.source == .battery, let p = battery.percent else { return false }
        return p < threshold
    }
}

/// When to warn that ShutAwake (disablesleep) is still ON as the owner steps away.
///
/// "Stepping away" is the screen locking or the display going to sleep (lid closed, power/sleep key,
/// Apple menu > Sleep while sleep is disabled, idle display sleep). At most one warning per away period:
/// the lock screen's own display sleep right after a lock must not warn twice.
public struct AwayWarning: Sendable {
    public private(set) var warnedThisAway = false

    public init() {}

    /// Call when the screen locks or the display sleeps. True means: warn now.
    public mutating func steppedAway(state: SleepState, enabled: Bool) -> Bool {
        guard enabled, state == .on, !warnedThisAway else { return false }
        warnedThisAway = true
        return true
    }

    /// Call when the owner is back: the screen unlocked, or the display woke while not locked.
    public mutating func cameBack() { warnedThisAway = false }
}
