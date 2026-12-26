// SPDX-License-Identifier: MPL-2.0

import AVFoundation
@testable import Meiri_Hanzi
@testable import MeiriHanziCore
import Testing

private final class FakeSynthesizer: SpeechSynthesizing {
    private(set) var events: [String] = []
    private(set) var utterances: [AVSpeechUtterance] = []

    func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool {
        events.append(boundary == .immediate ? "stop" : "stop at word")
        return true
    }

    func speak(_ utterance: AVSpeechUtterance) {
        events.append("speak \(utterance.speechString)")
        utterances.append(utterance)
    }
}

struct ReadingSpeechTests {
    @Test func playsTheReadingWithAMandarinVoice() {
        let synthesizer = FakeSynthesizer()
        let voice = AVSpeechSynthesisVoice()
        var requested: [String] = []
        let speech = ReadingSpeech(synthesizer: synthesizer, voice: { requested.append($0); return voice })

        #expect(speech.play(Lesson.Reading(pinyin: "xíng", meanings: ["go"]), of: "行"))
        #expect(requested == ["zh-CN"])
        #expect(synthesizer.utterances.first?.voice === voice)
        #expect(synthesizer.utterances.first?.rate == 0.42)
    }

    @Test func switchingReadingsCutsOffThePreviousOne() {
        let synthesizer = FakeSynthesizer()
        let speech = ReadingSpeech(synthesizer: synthesizer, voice: { _ in AVSpeechSynthesisVoice() })
        let xing = Lesson.Reading(pinyin: "xíng", meanings: ["go"])
        let hang = Lesson.Reading(pinyin: "háng", meanings: ["row"], audioOverride: "航")

        speech.play(xing, of: "行")
        speech.play(hang, of: "行")
        speech.stop()

        #expect(synthesizer.events == ["stop", "speak 行", "stop", "speak 航", "stop"])
    }

    @Test func speaksAWholeWordAsWritten() {
        let synthesizer = FakeSynthesizer()
        let speech = ReadingSpeech(synthesizer: synthesizer, voice: { _ in AVSpeechSynthesisVoice() })

        #expect(speech.play("银行"))
        #expect(synthesizer.events == ["stop", "speak 银行"])
    }

    @Test func missingVoiceSpeaksNothing() {
        let synthesizer = FakeSynthesizer()
        let speech = ReadingSpeech(synthesizer: synthesizer, voice: { _ in nil })

        #expect(!speech.play(Lesson.Reading(pinyin: "xíng", meanings: ["go"]), of: "行"))
        #expect(!synthesizer.events.contains { $0.hasPrefix("speak") })
    }
}
