// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.reminder

import android.app.Notification
import android.app.NotificationManager
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.work.WorkInfo
import androidx.work.WorkManager
import androidx.work.testing.WorkManagerTestInitHelper
import dev.veeso.meirihanzi.ClockRule
import dev.veeso.meirihanzi.allowNotifications
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.eventually
import java.time.Duration
import java.time.LocalDate
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TestRule
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class ReminderDeliveryTest {
    @get:Rule val clock = ClockRule()

    @get:Rule val notifications: TestRule = allowNotifications()

    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val preferences = Preferences(context)
    private val manager = context.getSystemService(NotificationManager::class.java)

    @Before fun turnOn() = runBlocking {
        WorkManagerTestInitHelper.initializeTestWorkManager(context)
        preferences.setReminder(true)
        ReminderScheduler.activate(context)
    }

    @Test fun visitAimsAtTomorrowEvening() = runBlocking {
        assertEquals(30, pending().size)
        assertEquals(LocalDate.of(2026, 1, 2), pending().min())
        assertEquals(LocalDate.of(2026, 1, 31), pending().max())
        assertDelay(hours = 30)
        // Opening the app the next noon uses up that day.
        clock.set("2026-01-02T12:00")
        ReminderScheduler.activate(context)
        assertEquals(LocalDate.of(2026, 1, 3), pending().min())
        assertDelay(hours = 30)
    }

    @Test fun deliversOnceThenQueuesTheNextDay() = runBlocking {
        clock.set("2026-01-02T18:00")
        val first = queued().single()
        WorkManagerTestInitHelper.getTestDriver(context)!!.setInitialDelayMet(first.id)
        eventually("the reminder") { shown().isNotEmpty() }
        assertEquals("猎 is today’s Hanzi", shown().single().extras.getString(Notification.EXTRA_TITLE))
        eventually("the next reminder") { queued().any { it.id != first.id } }
        assertEquals(LocalDate.of(2026, 1, 3), pending().min())
        assertDelay(hours = 24)
        // Opening the app takes the notification away.
        ReminderScheduler.activate(context)
        eventually("no notification") { shown().isEmpty() }
    }

    @Test fun failedSaveIsRetriedWithoutLosingAnyReminder() = runBlocking {
        clock.set("2026-01-02T18:00")
        val first = queued().single()
        val before = pending()
        val driver = WorkManagerTestInitHelper.getTestDriver(context)!!
        // Every settings write fails, as with full storage.
        val folder = context.filesDir.resolve("datastore")
        assertTrue(folder.setWritable(false))
        try {
            driver.setInitialDelayMet(first.id)
            eventually("the retry") { work(first).run { state == WorkInfo.State.ENQUEUED && runAttemptCount == 1 } }
            assertEquals(before, pending())
            assertEquals(first.id, queued().single().id)
            assertTrue(shown().isEmpty())
        } finally {
            folder.setWritable(true)
        }
        driver.setInitialDelayMet(first.id)
        eventually("the reminder") { shown().size == 1 }
        eventually("the end of the retry") { work(first).state == WorkInfo.State.SUCCEEDED }
        assertEquals(before - LocalDate.of(2026, 1, 2), pending())
        assertDelay(hours = 24)
    }

    @Test fun clockChangeKeepsTheDates() = runBlocking {
        val before = pending()
        clock.set("2026-01-10T12:00")
        ReminderScheduler.reconcile(context)
        assertEquals(before, pending())
        // January 10 is still pending, and the days before it are never delivered.
        assertDelay(hours = 6)
    }

    @Test fun turningItOffCancels() = runBlocking {
        preferences.setReminder(false)
        ReminderScheduler.activate(context)
        assertTrue(pending().isEmpty())
        assertTrue(queued().isEmpty())
    }

    private suspend fun pending(): Set<LocalDate> = preferences.state.first().pendingReminders

    private fun queued(): List<WorkInfo> = WorkManager.getInstance(context)
        .getWorkInfosByTag(ReminderWorker::class.java.name).get().filter { !it.state.isFinished }

    private fun work(info: WorkInfo): WorkInfo = WorkManager.getInstance(context).getWorkInfoById(info.id).get()!!

    private fun assertDelay(hours: Long) =
        assertEquals(Duration.ofHours(hours).toMillis(), queued().single().initialDelayMillis)

    private fun shown(): List<Notification> =
        manager.activeNotifications.filter { it.id == ReminderScheduler.NOTIFICATION }.map { it.notification }
}
