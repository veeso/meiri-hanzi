// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetHostView
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.provider.Settings
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.ExperimentalGlanceApi
import androidx.glance.appwidget.runComposition
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.work.WorkInfo
import androidx.work.WorkManager
import androidx.work.testing.WorkManagerTestInitHelper
import dev.veeso.meirihanzi.ClockRule
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.eventually
import dev.veeso.meirihanzi.shell
import java.time.Clock
import java.time.Duration
import java.time.ZoneId
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetRefreshTest {
    @get:Rule val clock = ClockRule()

    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val context = instrumentation.targetContext
    private lateinit var host: Host
    private lateinit var view: AppWidgetHostView

    @Before fun start() {
        WorkManagerTestInitHelper.initializeTestWorkManager(context)
        shell("appwidget grantbind --package ${context.packageName} --user 0")
        instrumentation.runOnMainSync {
            host = Host(context)
            host.startListening()
        }
    }

    @After fun stop() = instrumentation.runOnMainSync {
        host.stopListening()
        host.deleteHost()
    }

    @Test fun placedWidgetIsRefreshedAfterMidnightUntilRemoved() = runBlocking {
        WidgetRefresh.refresh(context)
        assertTrue(queued<MidnightWorker>().isEmpty())
        Preferences(context).setIncludeWords(false)
        place()
        eventually("January 1") { "猎" in descriptions(view) }
        eventually("the midnight refresh") { queued<MidnightWorker>().isNotEmpty() }
        assertEquals(Duration.ofMinutes(12 * 60 + 1).toMillis(), queued<MidnightWorker>().single().initialDelayMillis)
        assertEquals(1, queued<RecoveryWorker>().size)

        clock.set("2026-01-02T00:01")
        val first = queued<MidnightWorker>().single()
        WorkManagerTestInitHelper.getTestDriver(context)!!.setInitialDelayMet(first.id)
        eventually("January 2") { "彩" in descriptions(view) }
        eventually("the next midnight") { queued<MidnightWorker>().any { it.id != first.id } }

        host.deleteHost()
        WidgetRefresh.refresh(context)
        eventually("no refresh work") { queued<MidnightWorker>().isEmpty() && queued<RecoveryWorker>().isEmpty() && queued<FontSizeWorker>().isEmpty() }
    }

    @Test fun placedWidgetFollowsTheFontSize() = runBlocking {
        val before = Settings.System.getString(context.contentResolver, Settings.System.FONT_SCALE)
        shell("settings put system font_scale 1.0")
        try {
            place()
            eventually("the widget") { pinyinSize() > 0 }
            eventually("the wait for a new size") { queued<FontSizeWorker>().size == 1 }
            val size = pinyinSize()
            val first = queued<FontSizeWorker>().single()
            shell("settings put system font_scale 1.3")
            eventually("the new font size") { context.resources.configuration.fontScale == 1.3f }
            WorkManagerTestInitHelper.getTestDriver(context)!!.setAllConstraintsMet(first.id)
            eventually("larger text") { pinyinSize() > size * 1.2f }
            eventually("the next wait") { queued<FontSizeWorker>().any { it.id != first.id } }
        } finally {
            shell(if (before == null) "settings delete system font_scale" else "settings put system font_scale $before")
        }
    }

    private fun pinyinSize(): Float = view.findViewById<TextView>(R.id.widget_text)?.textSize ?: 0f

    /** A launcher reports several sizes, and one load serves them all. Each load reads the date once. */
    @OptIn(ExperimentalGlanceApi::class)
    @Test fun widgetLoadsOnceUntilSomethingChanges() = runBlocking {
        Preferences(context).setIncludeWords(false)
        val drawn = mutableListOf<List<String>>()
        val loads = AtomicInteger()
        fun count(clock: Clock) = object : Clock() {
            override fun instant() = clock.instant().also { loads.incrementAndGet() }
            override fun getZone() = clock.zone
            override fun withZone(zone: ZoneId) = clock.withZone(zone)
        }
        AppClock.fixed = count(AppClock.fixed!!)
        val sizes = listOf(DpSize(179.dp, 202.dp), DpSize(393.dp, 107.dp))
        // On the main thread, as Glance's own worker. Elsewhere it can publish an empty view first.
        val widget = launch(Dispatchers.Main) {
            SquareWidget().runComposition(context, sizes = sizes).collect { views ->
                drawn += descriptions(views.apply(context, FrameLayout(context)))
            }
        }
        eventually("the widget") { drawn.isNotEmpty() }
        // A second load would follow the first within milliseconds.
        delay(2_000)
        assertEquals(listOf(listOf("猎")), drawn)
        assertEquals(1, loads.get())
        clock.set("2026-01-02T00:01")
        AppClock.fixed = count(AppClock.fixed!!)
        WidgetRefresh.changes.value += 1
        eventually("January 2") { drawn.last() == listOf("彩") }
        delay(2_000)
        assertEquals(2, loads.get())
        widget.cancelAndJoin()
    }

    private fun place() = instrumentation.runOnMainSync {
        val manager = AppWidgetManager.getInstance(context)
        val id = host.allocateAppWidgetId()
        val provider = ComponentName(context, SquareWidgetReceiver::class.java)
        // As large as on the Pixel launcher, which leaves room for larger text.
        val size = Bundle().apply {
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 179)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 179)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 202)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 202)
        }
        check(manager.bindAppWidgetIdIfAllowed(id, provider, size)) { "The widget could not be placed" }
        view = host.createView(context, id, manager.getAppWidgetInfo(id))
    }

    private inline fun <reified T> queued(): List<WorkInfo> =
        WorkManager.getInstance(context).getWorkInfosByTag(T::class.java.name).get().filter { !it.state.isFinished }

    private class Host(context: Context) : AppWidgetHost(context, 1) {
        override fun onCreateView(context: Context, id: Int, info: AppWidgetProviderInfo?) = AppWidgetHostView(context)
    }

    /** The character is drawn, so only its description says which one it is. */
    private fun descriptions(view: View): List<String> =
        listOfNotNull(view.contentDescription?.toString()) +
            if (view is ViewGroup) (0 until view.childCount).flatMap { descriptions(view.getChildAt(it)) } else emptyList()
}
