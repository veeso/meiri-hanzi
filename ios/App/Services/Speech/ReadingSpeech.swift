// SPDX-License-Identifier: MPL-2.0

import AVFoundation
import MeiriHanziCore

protocol SpeechSynthesizing: AnyObject {
    @discardableResult func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool
    func speak(_ utterance: AVSpeechUtterance)
}

extension AVSpeechSynthesizer: SpeechSynthesizing {}

/// Speaks one lesson reading or word at a time with a Mandarin voice.
final class ReadingSpeech {
    private let synthesizer: any SpeechSynthesizing
    private let voice: (String) -> AVSpeechSynthesisVoice?

    init(
        synthesizer: any SpeechSynthesizing = AVSpeechSynthesizer(),
        voice: @escaping (String) -> AVSpeechSynthesisVoice? = AVSpeechSynthesisVoice.init(language:)
    ) {
        self.synthesizer = synthesizer
        self.voice = voice
    }

    /// Speaks the reading's override or the character, as `play(_:)` does.
    @discardableResult
    func play(_ reading: Lesson.Reading, of character: String) -> Bool {
        play(reading.audioOverride ?? character)
    }

    /// Stops any current utterance, then speaks `text`.
    /// Returns false, speaking nothing, when no zh-CN voice is installed.
    @discardableResult
    func play(_ text: String) -> Bool {
        guard let voice = voice("zh-CN") else { return false }
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = 0.42
        synthesizer.speak(utterance)
        return true
    }

    /// Stops speech immediately.
    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}
