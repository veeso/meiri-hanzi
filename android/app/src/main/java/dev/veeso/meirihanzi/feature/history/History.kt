// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.history

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import dev.veeso.meirihanzi.scheduling.Day
import dev.veeso.meirihanzi.theme.hanzi
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.drop

private fun format(pattern: String) = DateTimeFormatter.ofPattern(pattern, Locale.US)

private val month = format("MMMM yyyy")
private val weekday = format("EEE")
private val spoken = format("EEEE, MMMM d")

/** The last 30 days as month grids of calendar pages that hide the reading. [days] is newest first. */
@Composable
fun HistoryGrid(days: List<Day>, onOpen: (LocalDate) -> Unit, modifier: Modifier = Modifier) {
    // Large text needs wider cells.
    val columns = if (LocalDensity.current.fontScale > 1.3f) 3 else 5
    Box(modifier.fillMaxSize(), Alignment.TopCenter) {
        LazyVerticalGrid(
            GridCells.Fixed(columns),
            Modifier.widthIn(max = 600.dp),
            contentPadding = PaddingValues(16.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            days.groupBy { YearMonth.from(it.date) }.forEach { (start, entries) ->
                item(start.toString(), { GridItemSpan(maxLineSpan) }) {
                    Text(
                        start.format(month),
                        style = MaterialTheme.typography.titleLarge,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.padding(top = 8.dp).semantics { heading() },
                    )
                }
                items(entries, key = { it.date.toString() }) { day ->
                    Cell(day, day.date == days.first().date) { onOpen(day.date) }
                }
            }
        }
    }
}

@Composable
private fun Cell(day: Day, isToday: Boolean, onClick: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    val label = "${if (isToday) "Today, " else ""}${day.date.format(spoken)}, ${day.spelling}"
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(10.dp),
        color = colors.surfaceContainerLowest,
        border = if (isToday) BorderStroke(2.dp, colors.primary) else null,
        modifier = Modifier.testTag("date-${day.date}").semantics { contentDescription = label },
    ) {
        // The description above says it all, so the texts inside stay quiet.
        Column(Modifier.clearAndSetSemantics {}, horizontalAlignment = Alignment.CenterHorizontally) {
            Text(
                if (isToday) "Today" else day.date.format(weekday).uppercase(Locale.US),
                style = MaterialTheme.typography.labelSmall,
                color = if (isToday) Color.White else colors.onSurfaceVariant,
                textAlign = TextAlign.Center,
                maxLines = 1,
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (isToday) colors.primary else colors.surfaceVariant)
                    .padding(vertical = 3.dp),
            )
            // A word of four characters shrinks to fit the cell.
            BasicText(
                hanzi(day.spelling),
                style = MaterialTheme.typography.headlineMedium.copy(color = colors.onSurface, textAlign = TextAlign.Center),
                autoSize = TextAutoSize.StepBased(minFontSize = 10.sp, maxFontSize = 28.sp),
                maxLines = 1,
                modifier = Modifier.fillMaxWidth().padding(start = 2.dp, end = 2.dp, top = 8.dp),
            )
            Text(
                "${day.date.dayOfMonth}",
                style = MaterialTheme.typography.labelMedium,
                color = colors.onSurfaceVariant,
                modifier = Modifier.padding(bottom = 8.dp),
            )
        }
    }
}

/**
 * Lessons of the window in a pager, newest on the left as in the grid. [date] is the source of truth: a swipe
 * reports the new one, and a change from outside, such as an arrow, turns the page. [page] also receives whether
 * the pager has settled on it, because its neighbors are composed too.
 */
@Composable
fun HistoryPager(
    days: List<Day>,
    date: LocalDate,
    onDate: (LocalDate) -> Unit,
    modifier: Modifier = Modifier,
    page: @Composable (Day, Boolean) -> Unit,
) {
    val index = days.indexOfFirst { it.date == date }.coerceAtLeast(0)
    val current by rememberUpdatedState(days)
    // Not saved: a restored page would show another day before turning to the date.
    val pager = remember { PagerState(index) { current.size } }
    val report by rememberUpdatedState(onDate)
    // While a turn asked from outside runs, the pages it passes are not the learner's choice.
    var turning by remember { mutableStateOf(false) }
    LaunchedEffect(index) {
        turning = true
        try {
            pager.animateScrollToPage(index)
        } catch (_: CancellationException) {
            // A newer date restarts this effect, which keeps turning. Otherwise a finger took over.
            ensureActive()
        }
        turning = false
    }
    LaunchedEffect(pager) {
        snapshotFlow { Triple(pager.settledPage, turning, pager.isScrollInProgress) }
            // The first value is the page it opened on.
            .drop(1)
            .collect { (settled, turning, scrolling) ->
                if (!turning && !scrolling) current.getOrNull(settled)?.let { report(it.date) }
            }
    }
    HorizontalPager(pager, modifier, key = { days[it].date.toString() }) { at ->
        // A neighbor that stays composed must not be read out as part of this lesson.
        val hidden = if (at == pager.currentPage) Modifier else Modifier.clearAndSetSemantics {}
        Box(hidden) { page(days[at], at == index && at == pager.settledPage) }
    }
}
