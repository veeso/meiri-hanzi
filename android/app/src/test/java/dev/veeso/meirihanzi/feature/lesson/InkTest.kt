// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class InkTest {
    @Test fun directionAndOrder() {
        val across = listOf(Point(100.0, 500.0), Point(900.0, 500.0))
        val down = listOf(Point(500.0, 900.0), Point(500.0, 100.0))
        val practice = Practice(listOf(across, down))
        assertFalse(practice.submit(down))
        assertFalse(practice.submit(across.reversed()))
        assertFalse(practice.submit(across.take(1)))
        assertTrue(practice.submit(listOf(across.first(), Point(480.0, 525.0), across.last())))
        assertTrue(practice.submit(down))
        assertEquals(2, practice.written)
        practice.restart()
        assertEquals(0, practice.written)
    }

    @Test fun freezeAndStep() {
        val player = Playback(3)
        player.play()
        player.advance(1.2)
        player.pause()
        player.advance(4.0)
        assertEquals(1.5, player.position, 0.001)
        player.next()
        assertEquals(2.0, player.position, 0.001)
    }
}
