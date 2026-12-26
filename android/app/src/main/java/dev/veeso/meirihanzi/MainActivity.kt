// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import dev.veeso.meirihanzi.data.TODAY

class MainActivity : ComponentActivity() {
    /** Counts widget and reminder opens, each of which returns the app to Today. */
    private var opens by mutableIntStateOf(0)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity still carries the intent it was started with.
        if (savedInstanceState == null) follow(intent)
        enableEdgeToEdge()
        setContent { Home(opens) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        follow(intent)
    }

    private fun follow(intent: Intent) {
        if (intent.data == TODAY) opens += 1
    }
}
