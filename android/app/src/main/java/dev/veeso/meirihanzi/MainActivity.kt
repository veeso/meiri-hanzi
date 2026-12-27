// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.content.Intent
import android.os.Bundle
import android.view.View
import android.view.ViewTreeObserver
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.lifecycleScope
import dev.veeso.meirihanzi.data.TODAY
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    private val model: HomeViewModel by viewModels()

    /** Counts widget and reminder opens, each of which returns the app to Today. */
    private var opens by mutableIntStateOf(0)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity still carries the intent it was started with.
        if (savedInstanceState == null) follow(intent)
        enableEdgeToEdge()
        lifecycleScope.launch {
            // Nothing is drawn, so the launch screen stays, until the choices are read. A forced appearance
            // would otherwise flash the other one.
            val content = findViewById<View>(android.R.id.content)
            val hold = ViewTreeObserver.OnPreDrawListener { false }
            content.viewTreeObserver.addOnPreDrawListener(hold)
            model.settings.first { it != null }
            content.viewTreeObserver.removeOnPreDrawListener(hold)
            setContent { Home(opens, model) }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        follow(intent)
    }

    private fun follow(intent: Intent) {
        if (intent.data == TODAY) opens += 1
    }
}
