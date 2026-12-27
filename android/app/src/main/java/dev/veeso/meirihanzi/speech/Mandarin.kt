// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.speech

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import kotlinx.coroutines.CompletableDeferred

/** Speaks one reading or word at a time with a Mandarin voice installed on the device. */
class Mandarin(
    private val context: Context,
    private val create: (Context, TextToSpeech.OnInitListener) -> TextToSpeech = ::TextToSpeech,
) {
    private var started = CompletableDeferred<Boolean>()
    private var engine = start(started)

    /** Counts [stop] calls, so that a request made before the engine was ready does not speak afterwards. */
    private var stops = 0

    private fun start(result: CompletableDeferred<Boolean>): TextToSpeech =
        create(context.applicationContext) { result.complete(it == TextToSpeech.SUCCESS) }

    /** Cuts off the previous utterance. Returns false, saying nothing, without an offline zh-CN voice. */
    suspend fun speak(text: String): Boolean {
        val requested = stops
        // An engine that failed to start never recovers, but the learner may have fixed the settings since.
        if (started.isCompleted && !started.await()) {
            engine.shutdown()
            started = CompletableDeferred()
            engine = start(started)
        }
        if (!started.await()) return false
        val voice = offlineVoice() ?: return false
        if (requested != stops) return true
        engine.voice = voice
        engine.setSpeechRate(0.85f)
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "lesson")
        return true
    }

    fun stop() {
        stops++
        engine.stop()
    }

    fun shutdown() {
        stop()
        engine.shutdown()
    }

    /** Lessons work offline, so a voice that needs the network does not count. */
    private fun offlineVoice(): Voice? = runCatching { engine.voices }.getOrNull().orEmpty()
        .filter {
            it.locale.language in setOf("zh", "cmn") &&
                it.locale.country in setOf("CN", "CHN") &&
                !it.isNetworkConnectionRequired &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
        }
        .sortedBy { it.name }
        .maxByOrNull { it.quality }
}
