import Testing
@testable import ShutAwakeCore

// Real `pmset -g` output captured on macOS 26 (OFF: the SleepDisabled line is absent).
private let pmsetOffMissingLine = """
System-wide power settings:
Currently in use:
 standby              1
 Sleep On Power Button 1
 hibernatefile        /var/vm/sleepimage
 powernap             1
 networkoversleep     0
 disksleep            10
 sleep                0 (sleep prevented by caffeinate, powerd)
 hibernatemode        3
 ttyskeepawake        1
 displaysleep         10
 tcpkeepalive         1
 lowpowermode         0
 womp                 1
"""

private let pmsetOn = """
System-wide power settings:
 SleepDisabled\t\t1
Currently in use:
 standby              1
 sleep                1
 displaysleep         10
"""

private let pmsetOffExplicit = """
System-wide power settings:
 SleepDisabled\t\t0
Currently in use:
 sleep                1
"""

@Suite struct SleepStateParsing {
    @Test func onWhenSleepDisabledIs1() {
        #expect(PmsetParser.sleepState(fromPmsetG: pmsetOn) == .on)
    }

    @Test func offWhenSleepDisabledIs0() {
        #expect(PmsetParser.sleepState(fromPmsetG: pmsetOffExplicit) == .off)
    }

    @Test func offWhenLineMissing() {
        #expect(PmsetParser.sleepState(fromPmsetG: pmsetOffMissingLine) == .off)
    }

    @Test func unknownWhenOutputEmpty() {
        #expect(PmsetParser.sleepState(fromPmsetG: "") == .unknown)
    }

    @Test func unknownWhenOutputIsGarbage() {
        #expect(PmsetParser.sleepState(fromPmsetG: "pmset: command not found\n") == .unknown)
    }

    @Test func unknownWhenValueIsUnexpected() {
        #expect(PmsetParser.sleepState(fromPmsetG: "System-wide power settings:\n SleepDisabled\t\t2\n") == .unknown)
    }

    @Test func ignoresSimilarlyNamedKeys() {
        let s = "System-wide power settings:\nCurrently in use:\n SleepDisabledFoo 1\n sleep 1\n"
        #expect(PmsetParser.sleepState(fromPmsetG: s) == .off)
    }
}

@Suite struct BatteryParsing {
    @Test func acCharged() {
        let s = "Now drawing from 'AC Power'\n -InternalBattery-0 (id=22806627)\t100%; charged; 0:00 remaining present: true\n"
        #expect(PmsetParser.battery(fromPmsetBatt: s) == BatteryInfo(source: .ac, percent: 100, status: "charged"))
    }

    @Test func onBatteryDischarging() {
        let s = "Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1234)\t63%; discharging; 4:12 remaining present: true\n"
        #expect(PmsetParser.battery(fromPmsetBatt: s) == BatteryInfo(source: .battery, percent: 63, status: "discharging"))
    }

    @Test func desktopWithoutBattery() {
        let s = "Now drawing from 'AC Power'\n"
        #expect(PmsetParser.battery(fromPmsetBatt: s) == BatteryInfo(source: .ac, percent: nil, status: nil))
    }

    @Test func emptyOutput() {
        #expect(PmsetParser.battery(fromPmsetBatt: "") == BatteryInfo(source: .unknown, percent: nil, status: nil))
    }
}

@Suite struct LowBatterySafety {
    let low = BatteryInfo(source: .battery, percent: 19, status: "discharging")

    @Test func turnsOffWhenOnAndLowOnBattery() {
        #expect(SafetyPolicy.shouldAutoTurnOff(state: .on, battery: low))
    }

    @Test func notAtExactlyThreshold() {
        #expect(!SafetyPolicy.shouldAutoTurnOff(state: .on, battery: BatteryInfo(source: .battery, percent: 20, status: nil)))
    }

    @Test func notWhenOnAC() {
        #expect(!SafetyPolicy.shouldAutoTurnOff(state: .on, battery: BatteryInfo(source: .ac, percent: 5, status: "charging")))
    }

    @Test func notWhenAlreadyOffOrUnknown() {
        #expect(!SafetyPolicy.shouldAutoTurnOff(state: .off, battery: low))
        #expect(!SafetyPolicy.shouldAutoTurnOff(state: .unknown, battery: low))
    }

    @Test func notWhenPercentUnknown() {
        #expect(!SafetyPolicy.shouldAutoTurnOff(state: .on, battery: BatteryInfo(source: .battery, percent: nil, status: nil)))
    }
}

@Suite struct AwayWarningTests {
    /// Runs a sequence of "stepped away" events and returns which ones warned.
    private func away(_ w: inout AwayWarning, _ state: SleepState, enabled: Bool = true) -> Bool {
        w.steppedAway(state: state, enabled: enabled)
    }

    @Test func warnsOnceWhenOnAndEnabled() {
        var w = AwayWarning()
        let first = away(&w, .on)
        // Lock, then the lock screen's display sleep: only one warning.
        let second = away(&w, .on)
        #expect(first && !second)
    }

    @Test func warnsAgainAfterComingBack() {
        var w = AwayWarning()
        let first = away(&w, .on)
        w.cameBack()
        let again = away(&w, .on)
        #expect(first && again)
    }

    @Test func silentWhenOffUnknownOrDisabled() {
        var w = AwayWarning()
        let results = [away(&w, .off), away(&w, .unknown), away(&w, .on, enabled: false)]
        #expect(results == [false, false, false])
        // None of those count as a warning, so the next real one still fires.
        let real = away(&w, .on)
        #expect(real)
    }
}
