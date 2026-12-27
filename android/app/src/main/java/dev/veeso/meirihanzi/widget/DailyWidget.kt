// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.text.SpannableString
import android.text.style.StyleSpan
import android.util.TypedValue
import android.widget.RemoteViews
import androidx.annotation.LayoutRes
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.core.graphics.createBitmap
import androidx.glance.ColorFilter
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.wrapContentSize
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.BundledCatalog
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.data.StrokeData
import dev.veeso.meirihanzi.data.todayLink
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.filter
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.withContext

/** Today's lesson as a widget shows it. */
private data class WidgetLesson(
    val spelling: String,
    val pinyin: String,
    val gloss: String,
    val isWord: Boolean,
    /** The character drawn from its outlines; `null` for a word or without a usable diagram. */
    val outline: Bitmap?,
)

/** The same schedule and saved choices as Today, or `null` when the lessons cannot be read. Off Glance's main thread. */
private suspend fun load(context: Context, drawOutline: Boolean): WidgetLesson? = withContext(Dispatchers.Default) {
    try {
        val settings = Preferences(context).state.first()
        val schedule = BundledCatalog.schedule(context)
        val day = schedule.recent(AppClock.today(), schedule.selection(settings.collections), settings.includeWords).first()
        val word = if (day.isWord) schedule.catalog.word(day.spelling) else null
        if (word != null) {
            WidgetLesson(word.chinese, word.pinyin, word.english, true, null)
        } else {
            val lesson = schedule.catalog.lesson(day.spelling) ?: dev.veeso.meirihanzi.catalog.Lesson.SAMPLE
            val outline = if (drawOutline) outline(context, lesson.character) else null
            WidgetLesson(lesson.character, lesson.pinyin, lesson.gloss, false, outline)
        }
    } catch (error: CancellationException) {
        throw error
    } catch (_: Exception) {
        null
    }
}

private suspend fun outline(context: Context, character: String): Bitmap? {
    val outlines = StrokeData.strokes(context, character)?.outlines ?: return null
    val paths = outlines.mapNotNull(StrokeData::outline)
    if (paths.size != outlines.size) return null
    val bitmap = createBitmap(256, 256)
    val canvas = Canvas(bitmap)
    canvas.scale(256 / 1024f, 256 / 1024f)
    val ink = Paint(Paint.ANTI_ALIAS_FLAG)
    paths.forEach { canvas.drawPath(it, ink) }
    return bitmap
}

private val ink = ColorProvider(day = Color(0xFF1F1B18), night = Color(0xFFF4EDE3))

abstract class DailyWidget(private val square: Boolean) : GlanceAppWidget() {
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val loaded = WidgetRefresh.changes.value
        val initial = load(context, square)
        coroutineScope {
            // Out here, because Glance composes the content once for every size the launcher reports.
            val lessons = WidgetRefresh.changes
                .filter { it != loaded }
                .map { load(context, square) }
                .stateIn(this, SharingStarted.Eagerly, initial)
            provideContent {
                val change by WidgetRefresh.changes.collectAsState()
                val lesson by lessons.collectAsState()
                // Read here, so that a refresh follows a new font size even for the same lesson.
                val scale = change.let { fontScale(context) }
                Paper(context) {
                    val current = lesson
                    when {
                        current == null -> Text("Open Meiri Hanzi", style = TextStyle(color = ink))
                        square -> Square(current, scale)
                        else -> Rectangle(current, scale)
                    }
                }
            }
        }
    }
}

/** A small Home Screen or lock screen square: the character on rice paper with the 每日汉字 seal. */
class SquareWidget : DailyWidget(square = true)

/** A compact row: spelling, pinyin and meaning. */
class RectangleWidget : DailyWidget(square = false)

/**
 * Text sizes are set in dp and computed here from the widget's size and the font size setting. Widgets cannot
 * shrink text to fit, and a size in sp would outgrow the widget once the setting changes. [FontSizeWorker]
 * follows such a change.
 */
private const val HEADWORD_LINE = 1.5f
private const val PINYIN_LINE = 1.4f
private const val GLOSS_LINE = 1.4f

/** How much larger the font size setting makes small text. */
private fun fontScale(context: Context): Float {
    val metrics = context.resources.displayMetrics
    return TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, 14f, metrics) / (14f * metrics.density)
}

/** The width of [text] at size 1, with some room for rounding. */
private fun width(text: String, typeface: Typeface): Float {
    val paint = Paint().apply {
        textSize = 100f
        this.typeface = typeface
    }
    return paint.measureText(text) / 100 * 1.05f
}

/** The space inside the paper's padding, which a low widget reduces. */
private val padding @Composable get() = (LocalSize.current.height / 8).coerceAtMost(12.dp)
private val room @Composable get() = LocalSize.current.run { DpSize(width - 24.dp, height - padding * 2) }

@Composable
private fun Paper(context: Context, content: @Composable () -> Unit) {
    Box(
        GlanceModifier
            .fillMaxSize()
            .appWidgetBackground()
            .background(ImageProvider(R.drawable.widget_paper))
            .clickable(actionStartActivity(todayLink(context)))
            .padding(horizontal = 12.dp, vertical = padding),
        contentAlignment = Alignment.CenterStart,
    ) { content() }
}

/** One text in the style of [layout], [size] dp large. */
@Composable
private fun Line(@LayoutRes layout: Int, text: CharSequence, size: Float, modifier: GlanceModifier = GlanceModifier, lines: Int = 1) {
    val views = RemoteViews(LocalContext.current.packageName, layout)
    views.setTextViewText(R.id.widget_text, text)
    views.setTextViewTextSize(R.id.widget_text, TypedValue.COMPLEX_UNIT_DIP, size)
    views.setInt(R.id.widget_text, "setMaxLines", lines)
    // Glance fills the parent with these views unless told otherwise.
    AndroidRemoteViews(views, modifier.wrapContentSize())
}

@Composable
private fun Square(lesson: WidgetLesson, wanted: Float) {
    val room = room
    val head = minOf(60f, room.height.value / 2)
    fun fit(lines: Int) = (room.height.value - head) / (17 * PINYIN_LINE + 13 * GLOSS_LINE * lines)
    // The second line of a long meaning goes before the text gets smaller than usual.
    val lines = if (fit(2) >= 1) 2 else 1
    val scale = minOf(wanted, fit(lines))
    val pinyin = minOf(17 * scale, room.width.value / width(lesson.pinyin, Typeface.SERIF))
    Column(GlanceModifier.fillMaxSize()) {
        Row(GlanceModifier.fillMaxWidth()) {
            Box(GlanceModifier.defaultWeight()) { Headword(lesson, head, room.width.value - 28, wanted) }
            AndroidRemoteViews(RemoteViews(LocalContext.current.packageName, R.layout.widget_seal), GlanceModifier.wrapContentSize())
        }
        Spacer(GlanceModifier.defaultWeight())
        val italic = SpannableString(lesson.pinyin).apply { setSpan(StyleSpan(Typeface.ITALIC), 0, length, 0) }
        Line(R.layout.widget_pinyin, italic, pinyin)
        Line(R.layout.widget_gloss, lesson.gloss, 13 * scale, lines = lines)
    }
}

/** The character or word in a space [height] tall and [width] wide, in dp, [wanted] times its usual size. */
@Composable
private fun Headword(lesson: WidgetLesson, height: Float, width: Float, wanted: Float) {
    val outline = lesson.outline
    if (outline != null) {
        Image(
            ImageProvider(outline),
            contentDescription = lesson.spelling,
            modifier = GlanceModifier.size(height.dp),
            colorFilter = ColorFilter.tint(ink),
        )
        return
    }
    // Longer words start smaller to stay beside the seal.
    val size = when (lesson.spelling.codePointCount(0, lesson.spelling.length)) {
        1 -> 46
        2 -> 30
        3 -> 22
        else -> 17
    }
    val fit = minOf(height / HEADWORD_LINE, width / width(lesson.spelling, Typeface.DEFAULT_BOLD))
    Line(R.layout.widget_headword, lesson.spelling, minOf(size * wanted, fit))
}

@Composable
private fun Rectangle(lesson: WidgetLesson, wanted: Float) {
    val room = room
    val headword = 22 * width(lesson.spelling, Typeface.DEFAULT_BOLD)
    val pinyin = 14 * width(lesson.pinyin, Typeface.SERIF)
    val stacked = minOf(
        room.height.value / (22 * HEADWORD_LINE + 14 * PINYIN_LINE + 13 * GLOSS_LINE),
        room.width.value / maxOf(headword, pinyin),
    )
    val beside = minOf(
        room.height.value / (22 * HEADWORD_LINE + 13 * GLOSS_LINE),
        (room.width.value - 8) / (headword + pinyin),
    )
    val scale = minOf(wanted, maxOf(stacked, beside))
    Column {
        if (stacked >= scale) {
            Line(R.layout.widget_headword, lesson.spelling, 22 * scale)
            Line(R.layout.widget_pinyin, lesson.pinyin, 14 * scale)
        } else {
            // Without room for three lines the pinyin moves up beside the headword.
            Row(verticalAlignment = Alignment.CenterVertically) {
                Line(R.layout.widget_headword, lesson.spelling, 22 * scale)
                Line(R.layout.widget_pinyin, lesson.pinyin, 14 * scale, GlanceModifier.padding(start = 8.dp))
            }
        }
        Line(R.layout.widget_gloss, lesson.gloss, 13 * scale)
    }
}
