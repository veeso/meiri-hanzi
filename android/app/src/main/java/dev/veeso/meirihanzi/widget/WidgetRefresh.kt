// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import androidx.glance.appwidget.updateAll
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import dev.veeso.meirihanzi.data.AppClock
import java.time.Duration
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update

/**
 * Keeps every placed widget current: at once on a change in the app, shortly after local midnight, and with a
 * periodic recovery in case Android delayed that. Each run reads the actual date.
 */
object WidgetRefresh {
    private const val MIDNIGHT = "widget-midnight"
    private const val RECOVERY = "widget-recovery"

    /** A widget that is still composing reloads when this changes. */
    internal val changes = MutableStateFlow(0)

    fun placed(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        return listOf(SquareWidgetReceiver::class.java, RectangleWidgetReceiver::class.java)
            .any { manager.getAppWidgetIds(ComponentName(context, it)).isNotEmpty() }
    }

    suspend fun refresh(context: Context) {
        val work = WorkManager.getInstance(context)
        if (!placed(context)) {
            work.cancelUniqueWork(MIDNIGHT)
            work.cancelUniqueWork(RECOVERY)
            return
        }
        changes.update { it + 1 }
        SquareWidget().updateAll(context)
        RectangleWidget().updateAll(context)
        schedule(context, ExistingWorkPolicy.REPLACE)
    }

    internal fun schedule(context: Context, policy: ExistingWorkPolicy) {
        val work = WorkManager.getInstance(context)
        val now = AppClock.now()
        val midnight = now.toLocalDate().plusDays(1).atStartOfDay(now.zone)
        val delay = Duration.between(now, midnight).plusMinutes(1)
        work.enqueueUniqueWork(
            MIDNIGHT,
            policy,
            OneTimeWorkRequestBuilder<MidnightWorker>().setInitialDelay(delay.toMillis(), TimeUnit.MILLISECONDS).build(),
        )
        work.enqueueUniquePeriodicWork(
            RECOVERY,
            ExistingPeriodicWorkPolicy.KEEP,
            PeriodicWorkRequestBuilder<RecoveryWorker>(6, TimeUnit.HOURS).build(),
        )
    }
}

private suspend fun redraw(context: Context, policy: ExistingWorkPolicy) {
    WidgetRefresh.changes.update { it + 1 }
    SquareWidget().updateAll(context)
    RectangleWidget().updateAll(context)
    if (WidgetRefresh.placed(context)) WidgetRefresh.schedule(context, policy)
}

/** Redraws after local midnight and queues the next one. */
class MidnightWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result {
        // Appended, because replacing would cancel this very run.
        redraw(applicationContext, ExistingWorkPolicy.APPEND_OR_REPLACE)
        return Result.success()
    }
}

class RecoveryWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result {
        redraw(applicationContext, ExistingWorkPolicy.REPLACE)
        return Result.success()
    }
}
