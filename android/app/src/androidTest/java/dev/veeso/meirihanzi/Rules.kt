// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.Manifest
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.rule.GrantPermissionRule
import dev.veeso.meirihanzi.data.AppClock
import java.time.Clock
import java.time.LocalDateTime
import java.time.ZoneId
import org.junit.rules.ExternalResource
import org.junit.rules.TestRule

/** Starts at noon on January 1, 2026, the first day of every schedule. */
class ClockRule : ExternalResource() {
    override fun before() = set("2026-01-01T12:00")

    override fun after() {
        AppClock.fixed = null
    }

    fun set(local: String) {
        val zone = ZoneId.systemDefault()
        AppClock.fixed = Clock.fixed(LocalDateTime.parse(local).atZone(zone).toInstant(), zone)
    }
}

/** Keeps the first launch's notification prompt off the screen. */
fun allowNotifications(): TestRule = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
    GrantPermissionRule.grant(Manifest.permission.POST_NOTIFICATIONS)
} else {
    // Before Android 13 there is no permission to grant, and no prompt.
    TestRule { base, _ -> base }
}

/** Runs [command] as the shell user and waits for it. */
fun shell(command: String) {
    val output = InstrumentationRegistry.getInstrumentation().uiAutomation.executeShellCommand(command)
    ParcelFileDescriptor.AutoCloseInputStream(output).use { it.readBytes() }
}

/** Polls for work that finishes on other threads. */
fun eventually(what: String, timeout: Long = 20_000, condition: () -> Boolean) {
    val end = System.currentTimeMillis() + timeout
    while (!condition()) {
        check(System.currentTimeMillis() < end) { "Timed out waiting for $what" }
        Thread.sleep(50)
    }
}
