// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import dev.veeso.meirihanzi.reminder.ReminderScheduler
import dev.veeso.meirihanzi.widget.WidgetRefresh
import java.io.IOException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** Reboots, updates and clock or time zone changes move 18:00 and midnight, even with the app closed. */
class ClockReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action !in ACTIONS) return
        val pending = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                try {
                    ReminderScheduler.reconcile(context.applicationContext)
                } catch (_: IOException) {
                    // The settings cannot be read. The queued reminder stays and checks the day when it runs.
                }
                WidgetRefresh.refresh(context.applicationContext)
            } finally {
                pending.finish()
            }
        }
    }

    private companion object {
        val ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
        )
    }
}
