// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.data

import android.content.Context
import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.scheduling.Schedule
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** The shipped lessons and schedule, read once per process by the app, widgets and reminders. */
object BundledCatalog {
    private val lock = Mutex()

    @Volatile
    private var loaded: Schedule? = null

    /** A failure is not kept, so the caller can retry. Nothing stands in for a lesson that did not load. */
    suspend fun schedule(context: Context): Schedule = loaded ?: lock.withLock {
        loaded ?: withContext(Dispatchers.IO) {
            Schedule(Catalog.load(context.applicationContext.assets::open))
        }.also { loaded = it }
    }
}
