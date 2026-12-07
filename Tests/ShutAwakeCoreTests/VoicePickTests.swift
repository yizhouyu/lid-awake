import Foundation
import Testing
@testable import ShutAwakeCore

private func v(_ name: String, _ lang: String = "en-US", q: Int = 1, novelty: Bool = false, eloquence: Bool = false) -> VoiceInfo {
    let id = eloquence ? "com.apple.eloquence.\(lang).\(name)" : "com.apple.voice.\(lang).\(name)"
    return VoiceInfo(identifier: id, name: name, language: lang, quality: q, isNovelty: novelty)
}

@Suite struct VoicePickTests {
    @Test func premiumBeatsEnhancedBeatsDefault() {
        let pick = VoicePick.best(from: [v("Samantha"), v("Evan", q: 2), v("Zoe", q: 3)])
        #expect(pick?.name == "Zoe")
    }

    @Test func preferredNameBreaksTies() {
        #expect(VoicePick.best(from: [v("Fred"), v("Kathy"), v("Samantha")])?.name == "Samantha")
        #expect(VoicePick.best(from: [v("Samantha", q: 2), v("Ava", q: 2)])?.name == "Ava")
    }

    @Test func skipsNoveltyAndEloquence() {
        let pick = VoicePick.best(from: [v("Zarvox", novelty: true), v("Flo", eloquence: true), v("Fred")])
        #expect(pick?.name == "Fred")
    }

    @Test func prefersUSOverOtherEnglish() {
        #expect(VoicePick.best(from: [v("Daniel", "en-GB", q: 3), v("Fred")])?.name == "Fred")
    }

    @Test func fallsBackToOtherEnglish() {
        #expect(VoicePick.best(from: [v("Daniel", "en-GB"), v("Thomas", "fr-FR")])?.name == "Daniel")
    }

    @Test func nilWhenNoEnglish() {
        #expect(VoicePick.best(from: [v("Thomas", "fr-FR"), v("Zarvox", novelty: true)]) == nil)
    }
}

@Suite struct SpokenWarningTests {
    @Test func keepsTheQuotedLineButDoesNotEndOnIt() {
        let t = SpokenWarning.text
        #expect(t.hasPrefix("The laptop will stay awake."))
        // Ending on "awake" lets a clipped final /k/ turn it into "away".
        #expect(!t.trimmingCharacters(in: .punctuationCharacters).lowercased().hasSuffix("awake"))
        #expect(SpokenWarning.rate > 0.35 && SpokenWarning.rate < 0.5)
    }
}
