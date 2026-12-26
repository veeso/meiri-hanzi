// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.content.Context
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** The host side of one widget: placing it starts the refresh work and removing the last one stops it. */
abstract class WidgetReceiver : GlanceAppWidgetReceiver() {
    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        refresh(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        refresh(context)
    }

    private fun refresh(context: Context) {
        val pending = goAsync()
        CoroutineScope(Dispatchers.Default).launch {
            try {
                WidgetRefresh.refresh(context.applicationContext)
            } finally {
                pending.finish()
            }
        }
    }
}

class SquareWidgetReceiver : WidgetReceiver() {
    override val glanceAppWidget = SquareWidget()
}

class RectangleWidgetReceiver : WidgetReceiver() {
    override val glanceAppWidget = RectangleWidget()
}
