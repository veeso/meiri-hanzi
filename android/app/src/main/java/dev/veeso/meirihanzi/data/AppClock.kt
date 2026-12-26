// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.data

import java.time.Clock
import java.time.LocalDate
import java.time.ZonedDateTime

/** The date that picks the lesson. */
object AppClock {
    /** Tests pin this. The app leaves it unset and follows the device's clock and time zone. */
    var fixed: Clock? = null

    fun now(): ZonedDateTime = ZonedDateTime.now(fixed ?: Clock.systemDefaultZone())

    fun today(): LocalDate = now().toLocalDate()
}
