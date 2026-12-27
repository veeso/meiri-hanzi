// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.speech

import android.content.Context
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class MandarinTest {
    /** A device engine with one offline Mandarin voice, which emulators do not have. */
    private class Engine(context: Context, private val works: Boolean) : TextToSpeech(context, {}) {
        val spoken = mutableListOf<String>()
        var closed = false

        override fun getVoices(): Set<Voice>? =
            if (works) setOf(Voice("cmn", Locale.CHINA, Voice.QUALITY_NORMAL, Voice.LATENCY_NORMAL, false, emptySet())) else null

        override fun setVoice(voice: Voice?) = SUCCESS

        override fun speak(text: CharSequence, queueMode: Int, params: Bundle?, utteranceId: String?): Int {
            spoken += text.toString()
            return SUCCESS
        }

        override fun shutdown() {
            closed = true
            super.shutdown()
        }
    }

    @Test fun speaksOnceTheEngineIsBack() = runBlocking(Dispatchers.Main) {
        val engines = mutableListOf<Engine>()
        var enabled = false
        val mandarin = Mandarin(InstrumentationRegistry.getInstrumentation().targetContext) { context, listener ->
            // Android may report a failed start before the constructor returns.
            listener.onInit(if (enabled) TextToSpeech.SUCCESS else TextToSpeech.ERROR)
            Engine(context, enabled).also { engines += it }
        }
        assertFalse(mandarin.speak("行"))
        enabled = true
        assertTrue(mandarin.speak("行"))
        assertEquals(listOf("行"), engines.last().spoken)
        assertTrue("A failed engine stayed open", engines.dropLast(1).all { it.closed })
        // A working engine is kept.
        val started = engines.size
        assertTrue(mandarin.speak("银行"))
        assertEquals(started, engines.size)
        mandarin.shutdown()
        assertTrue(engines.last().closed)
    }
}
