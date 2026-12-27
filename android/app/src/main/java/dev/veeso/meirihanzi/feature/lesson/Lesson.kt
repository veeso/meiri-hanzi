// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Example
import dev.veeso.meirihanzi.catalog.Lesson
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.data.Settings
import dev.veeso.meirihanzi.scheduling.Schedule
import dev.veeso.meirihanzi.theme.hanzi
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/**
 * The lesson for a character or a word. Every route shows this view. [date] and [collection] are set only
 * for a lesson opened from the daily schedule. Strokes play only while the lesson is [active].
 */
@Composable
fun Lesson(
    spelling: String,
    date: LocalDate?,
    collection: String?,
    catalog: Catalog,
    settings: Settings,
    session: LessonSession,
    onOpen: (String) -> Unit,
    onSpeak: (String) -> Unit,
    modifier: Modifier = Modifier,
    active: Boolean = true,
) {
    val word = if (catalog.lesson(spelling) == null) catalog.word(spelling) else null
    if (word != null) {
        WordLesson(word, date, catalog, onOpen, onSpeak, modifier)
    } else {
        val lesson = catalog.lesson(spelling) ?: Lesson.SAMPLE
        HanziLesson(lesson, date, collection, catalog, settings, session, onOpen, onSpeak, modifier, active)
    }
}

@Composable
private fun HanziLesson(
    lesson: Lesson,
    date: LocalDate?,
    collection: String?,
    catalog: Catalog,
    settings: Settings,
    session: LessonSession,
    onOpen: (String) -> Unit,
    onSpeak: (String) -> Unit,
    modifier: Modifier,
    active: Boolean,
) {
    StudyColumns(
        modifier = modifier,
        primary = { height ->
            date?.let { LessonDate(it) }
            // In a short landscape window the date and the whole grid stay on screen.
            val width = height?.let { (it - 100.dp).coerceIn(150.dp, 360.dp) } ?: 290.dp
            StrokePlayer(lesson.character, width, settings.speed, settings.autoPlay, session, active)
        },
        details = { alignment ->
            collection?.let { CollectionLabel(Schedule.collectionName(it)) }
            Pronunciation(lesson.pinyin, alignment) { onSpeak(spoken(lesson.readings.firstOrNull(), lesson)) }
            Gloss(lesson.gloss, alignment)
            if (lesson.readings.size > 1) {
                Section("Other readings") {
                    lesson.readings.drop(1).forEach { reading ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text(reading.pinyin, style = serif(MaterialTheme.typography.titleLarge))
                                Secondary(reading.meanings.joinToString("; "))
                            }
                            ListenButton(reading.pinyin) { onSpeak(spoken(reading, lesson)) }
                        }
                    }
                }
            }
            if (lesson.words.isNotEmpty()) {
                Section("Common words") {
                    // A common word opens its word lesson when the catalog has one.
                    lesson.words.forEach { word ->
                        CommonWord(word, catalog.word(word.chinese)?.let { { onOpen(word.chinese) } })
                    }
                }
            }
            lesson.sentence?.let { ExampleSentence(it) }
        },
    )
}

/** The reading's override or the character itself. */
private fun spoken(reading: Reading?, lesson: Lesson) = reading?.audioOverride ?: lesson.character

/**
 * One scrolling column, or two equal ones in a window wider than it is tall: the visual on the left and its
 * details on the right. [primary] receives the window height in landscape.
 */
@Composable
internal fun StudyColumns(
    modifier: Modifier,
    primary: @Composable ColumnScope.(Dp?) -> Unit,
    details: @Composable ColumnScope.(Alignment.Horizontal) -> Unit,
) {
    BoxWithConstraints(modifier.fillMaxSize()) {
        val spacing = Arrangement.spacedBy(24.dp)
        if (maxWidth > maxHeight) {
            val height = maxHeight
            Row(Modifier.fillMaxSize()) {
                Column(
                    Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp),
                    verticalArrangement = spacing,
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) { primary(height) }
                Column(
                    Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp),
                    verticalArrangement = spacing,
                ) { details(Alignment.Start) }
            }
        } else {
            Box(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), Alignment.TopCenter) {
                Column(
                    Modifier.widthIn(max = 600.dp).fillMaxWidth().padding(16.dp),
                    verticalArrangement = spacing,
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    primary(null)
                    details(Alignment.CenterHorizontally)
                }
            }
        }
    }
}

/** The character in the system font, shown until its strokes load or when it has none. */
@Composable
internal fun CharacterText(character: String, width: Dp) {
    val size = with(LocalDensity.current) { (width * 0.62f).toSp() }
    Text(hanzi(character), fontSize = size, modifier = Modifier.testTag("character"))
}

/** The square with the dashed guides of Chinese writing paper. */
@Composable
internal fun PracticeSquare(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    val guide = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f)
    Box(
        modifier
            .fillMaxWidth()
            .aspectRatio(1f)
            .background(MaterialTheme.colorScheme.surfaceContainerLowest)
            .border(1.dp, MaterialTheme.colorScheme.outlineVariant)
            .drawBehind {
                val dashes = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 5.dp.toPx()))
                listOf(
                    Offset.Zero to Offset(size.width, size.height),
                    Offset(0f, size.height) to Offset(size.width, 0f),
                    Offset(0f, size.height / 2) to Offset(size.width, size.height / 2),
                    Offset(size.width / 2, 0f) to Offset(size.width / 2, size.height),
                ).forEach { (from, to) -> drawLine(guide, from, to, 1.dp.toPx(), pathEffect = dashes) }
            },
        contentAlignment = Alignment.Center,
    ) { content() }
}

@Composable
internal fun LessonDate(date: LocalDate) {
    Secondary(
        date.format(DateTimeFormatter.ofPattern("MMMM d, yyyy", Locale.US)),
        Modifier.testTag("lesson-date"),
    )
}

@Composable
internal fun CollectionLabel(name: String) {
    Text(
        name,
        style = MaterialTheme.typography.labelLarge,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = Modifier
            .testTag("lessonCollection")
            .background(MaterialTheme.colorScheme.surfaceContainerLowest, CircleShape)
            .padding(horizontal = 12.dp, vertical = 4.dp),
    )
}

/** Pinyin with its listen button, which moves below once the text is too large to share a row. */
@Composable
internal fun Pronunciation(pinyin: String, alignment: Alignment.Horizontal, onSpeak: () -> Unit) {
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(12.dp, alignment),
        itemVerticalAlignment = Alignment.CenterVertically,
        modifier = Modifier.fillMaxWidth(),
    ) {
        Text(pinyin, style = serif(MaterialTheme.typography.displaySmall))
        ListenButton(pinyin, onSpeak)
    }
}

@Composable
private fun ListenButton(pinyin: String, onSpeak: () -> Unit) {
    FilledTonalIconButton(onSpeak, Modifier.size(48.dp)) {
        Icon(painterResource(R.drawable.ic_volume), "Listen to $pinyin")
    }
}

@Composable
internal fun Gloss(text: String, alignment: Alignment.Horizontal) {
    Text(
        text,
        style = MaterialTheme.typography.titleLarge,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        textAlign = if (alignment == Alignment.CenterHorizontally) TextAlign.Center else TextAlign.Start,
        modifier = Modifier.fillMaxWidth(),
    )
}

@Composable
private fun Section(title: String, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(
            title,
            style = serif(MaterialTheme.typography.titleLarge),
            fontWeight = FontWeight.Bold,
            modifier = Modifier.semantics { heading() },
        )
        content()
    }
}

@Composable
internal fun ExampleSentence(sentence: Example) {
    Section("Example sentence") {
        // TalkBack reads the sentence, its pinyin and translation together.
        Column(Modifier.semantics(mergeDescendants = true) {}.testTag("exampleSentence")) {
            Text(hanzi(sentence.chinese), style = MaterialTheme.typography.titleLarge)
            Text(sentence.pinyin, style = serif(MaterialTheme.typography.bodyLarge))
            Secondary(sentence.english)
        }
    }
}

@Composable
private fun CommonWord(word: Example, onClick: (() -> Unit)?) {
    Row(
        Modifier
            .fillMaxWidth()
            .testTag("commonWord")
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier.semantics(mergeDescendants = true) {}),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(hanzi(word.chinese), style = MaterialTheme.typography.headlineSmall)
            Text(word.pinyin, style = serif(MaterialTheme.typography.bodyLarge))
            Secondary(word.english)
        }
        if (onClick != null) {
            Icon(
                Icons.AutoMirrored.Filled.KeyboardArrowRight,
                null,
                tint = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

@Composable
private fun Secondary(text: String, modifier: Modifier = Modifier) {
    Text(text, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = modifier)
}

internal fun serif(style: androidx.compose.ui.text.TextStyle) = style.copy(fontFamily = FontFamily.Serif)
