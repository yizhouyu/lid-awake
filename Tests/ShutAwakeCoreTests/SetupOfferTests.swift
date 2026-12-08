import Testing
@testable import ShutAwakeCore

@Suite struct SetupOfferTests {
    @Test func offersOnTheFirstPasswordToggle() {
        #expect(SetupOffer().shouldOffer(ruleInstalled: false))
    }

    @Test func neverWhenTheRuleIsInstalled() {
        #expect(!SetupOffer().shouldOffer(ruleInstalled: true))
        #expect(!SetupOffer(declines: 1, passwordToggles: 99).shouldOffer(ruleInstalled: true))
    }

    /// Simulates toggles: each one offers if the policy says so; the owner always says "Just this once".
    /// Returns the 1-based toggle numbers that showed the offer.
    private func offersWhenAlwaysDeclining(toggles: Int) -> [Int] {
        var o = SetupOffer()
        var shown: [Int] = []
        for n in 1...toggles {
            if o.shouldOffer(ruleInstalled: false) {
                shown.append(n)
                o.declined()
            }
            o.toggledWithPassword()
        }
        return shown
    }

    @Test func justThisOnceAsksOnceMoreThenNever() {
        // First toggle, then again after 5 more password toggles, then never.
        #expect(offersWhenAlwaysDeclining(toggles: 100) == [1, 1 + SetupOffer.askAgainAfter])
    }

    @Test func notOnTheTogglesRightAfterADecline() {
        var o = SetupOffer()
        o.declined()
        for _ in 0..<(SetupOffer.askAgainAfter - 1) {
            o.toggledWithPassword()
            #expect(!o.shouldOffer(ruleInstalled: false))
        }
        o.toggledWithPassword()
        #expect(o.shouldOffer(ruleInstalled: false))
    }

    @Test func toleratesBadStoredValues() {
        #expect(SetupOffer(declines: -3, passwordToggles: -1) == SetupOffer())
    }
}
