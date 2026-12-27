// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel

/** The strokes, playback and writing attempt of one lesson on screen. */
class LessonSession {
    /** `null` until loaded, empty when the character has no usable diagram. */
    internal var strokes by mutableStateOf<List<Stroke>?>(null)
    internal var playback by mutableStateOf<Playback?>(null)

    /** Whether automatic playback has yet to start, because the lesson has not been the one on screen. */
    internal var waiting = false
    internal var practice by mutableStateOf<Practice?>(null)
    internal var showGuides by mutableStateOf(true)
    internal var restarts by mutableIntStateOf(0)
}

/** Keeps each open lesson's session across rotation. Nothing is saved once the lesson is left. */
class LessonViewModel : ViewModel() {
    private val sessions = mutableMapOf<String, LessonSession>()

    fun session(route: String): LessonSession = sessions.getOrPut(route) { LessonSession() }

    /** Drops the sessions of lessons that are no longer open. */
    fun retain(routes: Set<String>) {
        sessions.keys.retainAll(routes)
    }
}
