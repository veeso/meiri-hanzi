// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.speech

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import kotlinx.coroutines.CompletableDeferred

/** Speaks one reading or word at a time with a Mandarin voice installed on the device. */
class Mandarin(context: Context) {
    private val started = CompletableDeferred<Boolean>()
    private val engine = TextToSpeech(context.applicationContext) {
        started.complete(it == TextToSpeech.SUCCESS)
    }

    /** Counts [stop] calls, so that a request made before the engine was ready does not speak afterwards. */
    private var stops = 0

    /** Cuts off the previous utterance. Returns false, saying nothing, without an offline zh-CN voice. */
    suspend fun speak(text: String): Boolean {
        val requested = stops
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
