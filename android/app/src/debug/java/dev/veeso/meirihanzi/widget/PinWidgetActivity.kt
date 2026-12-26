// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Bundle

/**
 * Asks the launcher to pin a widget, for the store captures: `--es widget Square` or `Rectangle`.
 * Debug builds only.
 */
class PinWidgetActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val receiver = "${packageName}.widget.${intent.getStringExtra("widget")}WidgetReceiver"
        getSystemService(AppWidgetManager::class.java)
            .requestPinAppWidget(ComponentName(this, receiver), null, null)
        finish()
    }
}
