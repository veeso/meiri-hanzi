// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.review

import java.time.LocalDate
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ReviewStateTest {
    @Test fun launchPolicy() {
        var state = ReviewState.saved(-1, null, null)
        fun launch(offset: Long, version: String = "1.0"): Boolean {
            val day = LocalDate.of(2027, 1, 2).plusDays(offset).toEpochDay()
            val (next, request) = state.launch(day, version)
            state = ReviewState.saved(next.count, next.day, next.version)
            return request
        }
        for (day in listOf(1L, 1L, 3L, 2L, 4L, 8L)) assertFalse(launch(day))
        assertFalse(launch(9, ""))
        assertTrue(launch(9))
        assertFalse(launch(9, "1.1"))
        assertFalse(launch(128, "1.1"))
        assertFalse(launch(129))
        assertTrue(launch(129, "1.1"))
        assertFalse(launch(248, "1.2"))
        assertFalse(launch(300, "1.1"))
    }
}
