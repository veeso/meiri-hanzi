// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.reminder

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import androidx.core.app.NotificationManagerCompat
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.scheduling.REMINDER_TIME
import dev.veeso.meirihanzi.scheduling.reminderDates
import java.time.Duration
import java.time.LocalDate
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * One inexact notification per pending date, at 18:00 local time. The next one is a single piece of work;
 * delivering it queues the one after. Opening the app is the only thing that extends the 30 days.
 */
object ReminderScheduler {
    const val NOTIFICATION = 1
    const val CHANNEL = "daily"
    private const val WORK = "reminder"

    /** Serializes a delivery with the cancellation that opening the app makes. */
    val lock = Mutex()

    /** Whether Android lets a reminder through: the app's notifications and the channel are both on. */
    fun allowed(context: Context): Boolean {
        createChannel(context)
        val manager = NotificationManagerCompat.from(context)
        val channel = manager.getNotificationChannel(CHANNEL)
        return manager.areNotificationsEnabled() && channel?.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun createChannel(context: Context) {
        val channel = NotificationChannel(CHANNEL, "Daily reminder", NotificationManager.IMPORTANCE_DEFAULT)
        channel.description = "Today's Hanzi at 6 PM, on days you have not opened the app."
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    /**
     * Opening the app counts as today's visit: its notification goes, and the pending dates become tomorrow
     * through day 30.
     */
    suspend fun activate(context: Context) = lock.withLock {
        NotificationManagerCompat.from(context).cancel(NOTIFICATION)
        val preferences = Preferences(context)
        val dates = if (preferences.state.first().reminder && allowed(context)) {
            val now = AppClock.now()
            reminderDates(now.toLocalDate(), now.zone).map { it.toLocalDate() }.toSet()
        } else {
            emptySet()
        }
        preferences.setPendingReminders(dates)
        schedule(context, dates, ExistingWorkPolicy.REPLACE)
    }

    /** After a reboot or a clock or time zone change: aim again at the same dates, without adding any. */
    suspend fun reconcile(context: Context) = lock.withLock {
        val pending = Preferences(context).state.first().pendingReminders
        schedule(context, pending, ExistingWorkPolicy.REPLACE)
    }

    /** Queues the first pending date from today on; a passed 18:00 today runs at once. */
    fun schedule(context: Context, pending: Set<LocalDate>, policy: ExistingWorkPolicy) {
        val work = WorkManager.getInstance(context)
        val now = AppClock.now()
        val next = pending.filter { !it.isBefore(now.toLocalDate()) }.minOrNull()
        if (next == null) {
            work.cancelUniqueWork(WORK)
            return
        }
        val delay = Duration.between(now, next.atTime(REMINDER_TIME).atZone(now.zone)).coerceAtLeast(Duration.ZERO)
        val request = OneTimeWorkRequestBuilder<ReminderWorker>()
            .setInitialDelay(delay.toMillis(), TimeUnit.MILLISECONDS)
            .build()
        work.enqueueUniqueWork(WORK, policy, request)
    }
}
