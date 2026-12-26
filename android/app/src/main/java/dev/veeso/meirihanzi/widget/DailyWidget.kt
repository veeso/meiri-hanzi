// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.graphics.createBitmap
import androidx.glance.ColorFilter
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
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
import androidx.glance.text.FontFamily
import androidx.glance.text.FontStyle
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.data.AppClock
import dev.veeso.meirihanzi.data.BundledCatalog
import dev.veeso.meirihanzi.data.Preferences
import dev.veeso.meirihanzi.data.StrokeData
import dev.veeso.meirihanzi.data.todayLink
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.first

/** Today's lesson as a widget shows it. */
private data class WidgetLesson(
    val spelling: String,
    val pinyin: String,
    val gloss: String,
    val isWord: Boolean,
    /** The character drawn from its outlines; `null` for a word or without a usable diagram. */
    val outline: Bitmap?,
)

/** The same schedule and saved choices as Today, or `null` when the lessons cannot be read. */
private suspend fun load(context: Context, drawOutline: Boolean): WidgetLesson? = try {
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
private val soft = ColorProvider(day = Color(0xFF655D54), night = Color(0xFFBBB0A4))

abstract class DailyWidget(private val square: Boolean) : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val initial = load(context, square)
        provideContent {
            val change by WidgetRefresh.changes.collectAsState()
            val lesson by produceState(initial, change) { value = load(context, square) }
            Paper(context) {
                val current = lesson
                when {
                    current == null -> Text("Open Meiri Hanzi", style = TextStyle(color = ink))
                    square -> Square(current)
                    else -> Rectangle(current)
                }
            }
        }
    }
}

/** A small Home Screen or lock screen square: the character on rice paper with the 每日汉字 seal. */
class SquareWidget : DailyWidget(square = true)

/** A compact row: spelling, pinyin and meaning. */
class RectangleWidget : DailyWidget(square = false)

@Composable
private fun Paper(context: Context, content: @Composable () -> Unit) {
    Box(
        GlanceModifier
            .fillMaxSize()
            .appWidgetBackground()
            .background(ImageProvider(R.drawable.widget_paper))
            .clickable(actionStartActivity(todayLink(context)))
            .padding(12.dp),
        contentAlignment = Alignment.CenterStart,
    ) { content() }
}

@Composable
private fun Square(lesson: WidgetLesson) {
    Column(GlanceModifier.fillMaxSize()) {
        Row(GlanceModifier.fillMaxWidth()) {
            Box(GlanceModifier.defaultWeight()) { Headword(lesson) }
            Seal()
        }
        Spacer(GlanceModifier.defaultWeight())
        Text(
            lesson.pinyin,
            style = TextStyle(color = ink, fontSize = 17.sp, fontFamily = FontFamily.Serif, fontStyle = FontStyle.Italic),
            maxLines = 1,
        )
        Text(lesson.gloss, style = TextStyle(color = soft, fontSize = 13.sp), maxLines = 2)
    }
}

@Composable
private fun Headword(lesson: WidgetLesson) {
    val outline = lesson.outline
    if (outline != null) {
        Image(
            ImageProvider(outline),
            contentDescription = lesson.spelling,
            modifier = GlanceModifier.size(60.dp),
            colorFilter = ColorFilter.tint(ink),
        )
        return
    }
    // Widgets cannot shrink text to fit, so longer words start smaller to stay beside the seal.
    val size = when (lesson.spelling.codePointCount(0, lesson.spelling.length)) {
        1 -> 46.sp
        2 -> 30.sp
        3 -> 22.sp
        else -> 17.sp
    }
    Text(lesson.spelling, style = TextStyle(color = ink, fontSize = size, fontWeight = FontWeight.Bold), maxLines = 1)
}

@Composable
private fun Seal() {
    Box(GlanceModifier.size(28.dp).background(ImageProvider(R.drawable.widget_seal)), Alignment.Center) {
        Text(
            "每日\n汉字",
            style = TextStyle(
                color = ColorProvider(day = Color.White, night = Color.White),
                fontSize = 9.sp,
                fontWeight = FontWeight.Medium,
                textAlign = TextAlign.Center,
            ),
            maxLines = 2,
        )
    }
}

@Composable
private fun Rectangle(lesson: WidgetLesson) {
    Column {
        Text(lesson.spelling, style = TextStyle(color = ink, fontSize = 22.sp, fontWeight = FontWeight.Bold), maxLines = 1)
        Text(lesson.pinyin, style = TextStyle(color = ink, fontSize = 14.sp, fontFamily = FontFamily.Serif), maxLines = 1)
        Text(lesson.gloss, style = TextStyle(color = soft, fontSize = 13.sp), maxLines = 1)
    }
}
