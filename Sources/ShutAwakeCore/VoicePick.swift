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

/// What the "still ON" warning says, and how fast.
public enum SpokenWarning {
    /// Must not end on "awake": its final /k/ is a faint burst at the very end of the audio, and
    /// when the tail is clipped or muffled (lid closing over the speakers, audio winding down as
    /// the display sleeps) "stay awake" is heard as "stay away". A second sentence after it means
    /// anything lost at the end falls on that sentence, not on the key word.
    public static let text = "The laptop will stay awake. ShutAwake is still on."
    /// A little slower than AVSpeechUtteranceDefaultSpeechRate (0.5) so the words stay distinct.
    public static let rate: Float = 0.45
}
