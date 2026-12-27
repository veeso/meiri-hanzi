// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.unit.Velocity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Lesson
import dev.veeso.meirihanzi.catalog.WordLesson
import dev.veeso.meirihanzi.scheduling.Schedule
import dev.veeso.meirihanzi.theme.hanzi
import java.time.LocalDate
import kotlinx.coroutines.launch

/** A whole word with its characters side by side. The word stays on screen while its characters change. */
@Composable
internal fun WordLesson(
    word: WordLesson,
    date: LocalDate?,
    catalog: Catalog,
    onOpen: (String) -> Unit,
    onSpeak: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val characters = word.characters.mapNotNull { catalog.lesson(it) }
    // Saved, so that rotating or returning from a character keeps the card.
    val pager = rememberPagerState { characters.size }
    val scope = rememberCoroutineScope()
    StudyColumns(
        modifier = modifier,
        primary = {
            date?.let { LessonDate(it) }
            Text(
                hanzi(word.chinese),
                fontSize = 56.sp,
                lineHeight = 64.sp,
                textAlign = TextAlign.Center,
                modifier = Modifier.semantics { heading() }.testTag("wordSpelling"),
            )
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                characters.forEachIndexed { index, lesson ->
                    val selected = index == pager.currentPage
                    Surface(
                        selected = selected,
                        onClick = { scope.launch { pager.animateScrollToPage(index) } },
                        shape = RoundedCornerShape(10.dp),
                        color = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceContainerLowest,
                        modifier = Modifier
                            .defaultMinSize(minWidth = 52.dp, minHeight = 48.dp)
                            .testTag("component-$index")
                            .semantics { contentDescription = "${lesson.character}, character ${index + 1} of ${characters.size}" },
                    ) {
                        Text(hanzi(lesson.character), fontSize = 22.sp, modifier = Modifier.wrapContentSize().padding(8.dp))
                    }
                }
            }
            HorizontalPager(pager, Modifier.fillMaxWidth().nestedScroll(keepSwipes), pageSpacing = 16.dp) { page ->
                CharacterCard(
                    characters[page],
                    // Only the settled card answers to the tag.
                    Modifier.then(if (page == pager.currentPage) Modifier.testTag("component-card") else Modifier),
                    onOpen,
                )
            }
        },
        details = { alignment ->
            CollectionLabel(Schedule.collectionName(word.collection))
            Pronunciation(word.pinyin, alignment) { onSpeak(word.chinese) }
            Gloss(word.english, alignment)
            word.sentence?.let { ExampleSentence(it) }
        },
    )
}

/** A swipe past the first or last card stays on the card instead of turning a History page. */
private val keepSwipes = object : NestedScrollConnection {
    override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource) =
        available.copy(y = 0f)

    override suspend fun onPostFling(consumed: Velocity, available: Velocity) = available.copy(y = 0f)
}

@Composable
private fun CharacterCard(lesson: Lesson, modifier: Modifier, onOpen: (String) -> Unit) {
    Card(
        onClick = { onOpen(lesson.character) },
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLowest),
        modifier = modifier.fillMaxWidth(),
    ) {
        Column(
            Modifier.fillMaxWidth().padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(hanzi(lesson.character), fontSize = 72.sp, lineHeight = 80.sp)
            Text(lesson.pinyin, style = serif(MaterialTheme.typography.titleLarge))
            Text(lesson.gloss, color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
            Row(Modifier.padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Open lesson", color = MaterialTheme.colorScheme.primary, style = MaterialTheme.typography.labelLarge)
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.primary)
            }
        }
    }
}
