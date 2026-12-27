// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.content.Context
import android.content.res.Configuration
import android.view.View
import android.view.View.MeasureSpec
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.ExperimentalGlanceApi
import androidx.glance.appwidget.runComposition
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import dev.veeso.meirihanzi.ClockRule
import dev.veeso.meirihanzi.data.Preferences
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** Draws both widgets at the sizes a launcher gives them and looks at every line of text. */
@RunWith(AndroidJUnit4::class)
class WidgetTextTest {
    @get:Rule val clock = ClockRule()

    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    @Test fun textFitsAtEveryFontSize() {
        for (words in listOf(true, false)) {
            runBlocking { Preferences(instrumentation.targetContext).setIncludeWords(words) }
            for (scale in listOf(1f, 1.3f, 2f)) {
                // The Pixel launcher's default size and the smallest a learner can choose.
                for (size in listOf(DpSize(373.dp, 96.dp), DpSize(110.dp, 40.dp))) assertFits(RectangleWidget(), size, scale, 3)
                for (size in listOf(DpSize(179.dp, 202.dp), DpSize(110.dp, 110.dp))) {
                    // A character is drawn as an image.
                    assertFits(SquareWidget(), size, scale, if (words) 4 else 3)
                }
            }
        }
    }

    @Test fun largerTextStillGrows() {
        fun height(scale: Float) = texts(draw(RectangleWidget(), DpSize(373.dp, 96.dp), scale)).maxOf { it.textSize }
        assertTrue(height(1.3f) > height(1f) * 1.2f)
    }

    @Test fun onlyHanziUsesChineseForms() {
        for (widget in listOf(RectangleWidget(), SquareWidget())) {
            for (view in texts(draw(widget, DpSize(373.dp, 202.dp), 1f))) {
                assertEquals("${view.text}", isHanzi(view), view.textLocale.toLanguageTag() == "zh-Hans-CN")
            }
        }
    }

    private fun assertFits(widget: DailyWidget, size: DpSize, scale: Float, count: Int) {
        val texts = texts(draw(widget, size, scale))
        assertEquals(count, texts.size)
        for (view in texts) {
            val what = "${view.text} of ${widget.javaClass.simpleName} at $size and $scale"
            val lines = if (view.maxLines > 0) minOf(view.maxLines, view.layout.lineCount) else view.layout.lineCount
            assertTrue("Cut: $what", view.compoundPaddingTop + view.layout.getLineBottom(lines - 1) <= view.height)
            if (isHanzi(view)) {
                assertEquals("Not whole: $what", view.layout.lineCount, lines)
                assertEquals("Shortened: $what", 0, view.layout.getEllipsisCount(lines - 1))
            }
            var child: View = view
            while (true) {
                val parent = child.parent as? ViewGroup ?: break
                val inside = child.top >= 0 && child.left >= 0 && child.bottom <= parent.height && child.right <= parent.width
                assertTrue("Outside: $what", inside)
                child = parent
            }
        }
    }

    @OptIn(ExperimentalGlanceApi::class)
    private fun draw(widget: DailyWidget, size: DpSize, scale: Float): View {
        val base = instrumentation.targetContext
        val context = base.createConfigurationContext(Configuration(base.resources.configuration).apply { fontScale = scale })
        val views = runBlocking { widget.runComposition(context, sizes = listOf(size)).first() }
        lateinit var root: FrameLayout
        instrumentation.runOnMainSync {
            root = FrameLayout(context)
            root.addView(views.apply(context, root))
            root.measure(exactly(context, size.width.value), exactly(context, size.height.value))
            root.layout(0, 0, root.measuredWidth, root.measuredHeight)
        }
        return root
    }

    private fun exactly(context: Context, dp: Float) =
        MeasureSpec.makeMeasureSpec((dp * context.resources.displayMetrics.density).toInt(), MeasureSpec.EXACTLY)

    private fun texts(view: View): List<TextView> = when {
        // Before API 31, Glance sizes fixed-size views with a TextView inside an invisible container.
        view.visibility != View.VISIBLE -> emptyList()
        view is TextView -> listOf(view)
        view is ViewGroup -> (0 until view.childCount).flatMap { texts(view.getChildAt(it)) }
        else -> emptyList()
    }

    private fun isHanzi(view: TextView) =
        view.text.any { Character.UnicodeScript.of(it.code) == Character.UnicodeScript.HAN }
}
