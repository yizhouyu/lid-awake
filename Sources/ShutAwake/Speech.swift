import AVFoundation
import ShutAwakeCore

/// Speaks the "still ON" warning with the best English voice installed on this Mac.
/// Spoken at runtime instead of a bundled clip, so the repo ships no voice recording.
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    static let phrase = "The laptop will stay awake."

    // Kept alive for the whole app: a synthesizer that is released stops mid-sentence.
    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        synth.delegate = self
    }

    /// Chosen on every call, so a voice downloaded later (System Settings › Accessibility ›
    /// Spoken Content › System voice › Manage Voices) is used without restarting the app.
    static func bestVoice() -> AVSpeechSynthesisVoice? {
        let infos = AVSpeechSynthesisVoice.speechVoices().map { v in
            var novelty = false
            if #available(macOS 14, *) { novelty = v.voiceTraits.contains(.isNoveltyVoice) }
            return VoiceInfo(identifier: v.identifier, name: v.name, language: v.language,
                             quality: v.quality.rawValue, isNovelty: novelty)
        }
        if let best = VoicePick.best(from: infos), let v = AVSpeechSynthesisVoice(identifier: best.identifier) { return v }
        return AVSpeechSynthesisVoice(language: "en-US")
    }

    func speakWarning() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        let u = AVSpeechUtterance(string: Self.phrase)
        u.voice = Self.bestVoice()
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        u.volume = 1.0
        synth.speak(u)
        NSLog("ShutAwake: speaking warning with voice %@", u.voice?.identifier ?? "system default")
    }

    // Logged so `log show --predicate 'process == "ShutAwake"'` shows the warning was actually spoken.
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        NSLog("ShutAwake: warning spoken")
    }
}
