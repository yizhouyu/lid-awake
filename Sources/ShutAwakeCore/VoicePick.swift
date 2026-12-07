// Picks the voice for the spoken "still ON" warning from the voices installed on this Mac.
// Pure logic (no AVFoundation) so it can be unit-tested; the app maps AVSpeechSynthesisVoice to this.

public struct VoiceInfo: Sendable, Equatable {
    public let identifier: String
    public let name: String
    public let language: String   // BCP 47, e.g. "en-US"
    public let quality: Int       // AVSpeechSynthesisVoiceQuality raw value: 1 default, 2 enhanced, 3 premium
    public let isNovelty: Bool    // Zarvox, Bubbles, Bad News, …

    public init(identifier: String, name: String, language: String, quality: Int, isNovelty: Bool) {
        self.identifier = identifier
        self.name = name
        self.language = language
        self.quality = quality
        self.isNovelty = isNovelty
    }
}

public enum VoicePick {
    /// Natural-sounding Apple voices, best first, used to break ties at the same quality.
    public static let preferredNames = ["Ava", "Zoe", "Samantha", "Allison", "Susan", "Evan", "Nathan", "Tom", "Joelle", "Nicky"]

    /// The best en-US voice: highest quality (premium > enhanced > default), then a natural
    /// preferred name, skipping novelty and Eloquence voices (Eddy, Flo, …). Falls back to any
    /// other English voice, and returns nil only when no usable English voice is installed
    /// (the caller then lets the system pick its default for "en-US").
    public static func best(from voices: [VoiceInfo]) -> VoiceInfo? {
        let usable = voices.filter { !$0.isNovelty && !$0.identifier.contains(".eloquence.") }
        func rank(_ v: VoiceInfo) -> (Int, Int) {
            let i = preferredNames.firstIndex { v.name == $0 || v.name.hasPrefix($0 + " ") }
            return (v.quality, -(i ?? preferredNames.count))
        }
        func pick(_ vs: [VoiceInfo]) -> VoiceInfo? { vs.max { rank($0) < rank($1) } }
        return pick(usable.filter { $0.language == "en-US" })
            ?? pick(usable.filter { $0.language.hasPrefix("en") })
    }
}
