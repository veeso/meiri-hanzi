// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/**
 * Where a handwriting demonstration is: how many strokes are drawn and how far the active one has travelled
 * along its median. Starts with the complete character. Matches `StrokePlayback.swift`.
 */
class Playback(private val count: Int) {
    /** Strokes drawn, with the drawn share of the active one as the fraction. */
    var position by mutableDoubleStateOf(count.toDouble())
        private set
    var playing by mutableStateOf(false)
        private set

    var secondsPerStroke = 0.8

    /** Reduced motion: show strokes only once they are complete. */
    var discrete by mutableStateOf(false)

    /** Strokes fully drawn, from 0 to `count`. */
    val shown: Int get() = position.toInt()

    val complete: Boolean get() = shown == count

    /** The drawn share of stroke number [shown], from 0 up to 1. */
    val progress: Double get() = if (discrete) 0.0 else position - shown

    /** Index of the red stroke, if any. */
    val highlighted: Int?
        get() = when {
            progress > 0 -> shown
            shown in 1 until count -> shown - 1
            else -> null
        }

    /** One-based stroke number for the label. */
    val current: Int get() = if (progress > 0) shown + 1 else shown

    val canStepBackward: Boolean get() = shown > 0 || progress > 0

    /** Resumes, or replays a complete character. */
    fun play() {
        if (complete) position = 0.0
        playing = true
    }

    fun pause() {
        playing = false
    }

    fun next() {
        position = minOf(shown + 1, count).toDouble()
        playing = false
    }

    fun previous() {
        position = if (progress == 0.0) maxOf(shown - 1, 0).toDouble() else shown.toDouble()
        playing = false
    }

    /** Moves the pen along by [seconds] of active playback. */
    fun advance(seconds: Double) {
        if (!playing) return
        position = minOf(position + seconds / secondsPerStroke, count.toDouble())
        if (complete) playing = false
    }
}
