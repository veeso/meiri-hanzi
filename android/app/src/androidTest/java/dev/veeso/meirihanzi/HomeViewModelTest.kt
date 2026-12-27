// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi

import android.app.Application
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import dev.veeso.meirihanzi.data.StrokeSpeed
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class HomeViewModelTest {
    @get:Rule val clock = ClockRule()

    @Test fun onlyLessonChoicesRebuildTheDays() = runBlocking {
        val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application
        val store = ViewModelStore()
        val model = ViewModelProvider(store, ViewModelProvider.AndroidViewModelFactory(app))[HomeViewModel::class.java]
        suspend fun ready(matches: (HomeState.Ready) -> Boolean) =
            withTimeout(30_000) { model.state.first { it is HomeState.Ready && matches(it) } as HomeState.Ready }

        val before = ready { true }
        model.edit { toggleBookmark("行") }
        assertSame(before.days, ready { it.settings.bookmarks == listOf("行") }.days)
        model.edit { setSpeed(StrokeSpeed.FAST) }
        assertSame(before.days, ready { it.settings.speed == StrokeSpeed.FAST }.days)
        assertEquals("吭声", before.days.first().spelling)
        model.edit { setIncludeWords(false) }
        assertEquals("猎", ready { it.days.first().spelling != "吭声" }.days.first().spelling)
        store.clear()
    }

    @Test fun unreadableSettingsCanBeRetried() = runBlocking {
        val app = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application
        val file = app.filesDir.resolve("datastore/settings.preferences_pb")
        file.parentFile!!.mkdirs()
        assertTrue(file.createNewFile() && file.setReadable(false))
        val store = ViewModelStore()
        val model = ViewModelProvider(store, ViewModelProvider.AndroidViewModelFactory(app))[HomeViewModel::class.java]
        withTimeout(30_000) { model.state.first { it == HomeState.Failed } }
        // Nothing stands in for the saved choices.
        assertNull(model.settings.value?.getOrNull())
        assertTrue(file.setReadable(true))
        // On the main thread, like the Retry button: elsewhere the failed read may still be finishing.
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.load() }
        withTimeout(30_000) { model.state.first { it is HomeState.Ready } }
        // Later choices still arrive.
        model.edit { toggleBookmark("行") }
        withTimeout(30_000) { model.settings.first { it?.getOrNull()?.bookmarks == listOf("行") } }
        store.clear()
    }
}
