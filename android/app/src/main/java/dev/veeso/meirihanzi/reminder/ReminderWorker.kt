// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.reminder

import android.annotation.SuppressLint
import android.content.Context
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.WorkerParameters
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.BundledCatalog
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.data.todayIntent
import dev.veeso.meirihanzi.scheduling.Schedule
import dev.veeso.meirihanzi.scheduling.due
import dev.veeso.meirihanzi.scheduling.reminderText
import dev.veeso.meirihanzi.scheduling.remaining
import java.io.IOException
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.sync.withLock

/** Delivers today's reminder if it is still wanted, then queues the next. */
class ReminderWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result {
        // Loaded before the lock, so that opening the app is not held up by it.
        val schedule = BundledCatalog.schedule(applicationContext)
        return try {
            deliver(schedule)
            Result.success()
        } catch (_: IOException) {
            // The settings could not be read or saved: nothing showed and the dates stay, so try again later.
            Result.retry()
        }
    }

    private suspend fun deliver(schedule: Schedule) {
        ReminderScheduler.lock.withLock {
            val preferences = Preferences(applicationContext)
            val settings = preferences.state.first()
            // Everything is checked again now: the day, the permission, the dates left and the choices.
            val now = AppClock.now()
            val pending = remaining(now, settings.pendingReminders)
            // Consumed before it shows, so that a retry never notifies twice.
            preferences.setPendingReminders(pending)
            val enabled = settings.reminder && ReminderScheduler.allowed(applicationContext)
            if (due(now, settings.pendingReminders, enabled)) {
                val today = schedule.recent(now.toLocalDate(), schedule.selection(settings.collections), settings.includeWords)
                val text = reminderText(today.first(), schedule.catalog)
                notify(text.title, text.body)
            }
            // Appended, because replacing would cancel this very run.
            ReminderScheduler.schedule(applicationContext, pending, ExistingWorkPolicy.APPEND_OR_REPLACE)
        }
    }

    // The permission is part of `allowed`, checked just above.
    @SuppressLint("MissingPermission")
    private fun notify(title: String, body: String) {
        val notification = NotificationCompat.Builder(applicationContext, ReminderScheduler.CHANNEL)
            .setSmallIcon(R.drawable.ic_today)
            .setColor(applicationContext.getColor(R.color.vermilion))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(todayIntent(applicationContext))
            .setAutoCancel(true)
            .build()
        NotificationManagerCompat.from(applicationContext).notify(ReminderScheduler.NOTIFICATION, notification)
    }
}
