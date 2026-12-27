// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.components

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.theme.hanzi

/** One character or word with the readings and meanings to show. */
data class Row(val spelling: String, val readings: List<Reading>)

/** A rounded list of lessons. Each row reads as one element and opens its lesson. */
@Composable
fun LessonList(
    rows: List<Row>,
    tag: String,
    state: LazyListState,
    onOpen: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    Box(modifier.fillMaxSize(), Alignment.TopCenter) {
        LazyColumn(
            Modifier.widthIn(max = 600.dp).padding(horizontal = 16.dp, vertical = 12.dp)
                .clip(RoundedCornerShape(14.dp)),
            state,
        ) {
            itemsIndexed(rows, key = { _, row -> row.spelling }) { index, row ->
                Column(Modifier.background(MaterialTheme.colorScheme.surfaceContainerLowest)) {
                    LessonRow(row, Modifier.testTag("$tag-${row.spelling}").clickable { onOpen(row.spelling) })
                    if (index < rows.lastIndex) HorizontalDivider()
                }
            }
        }
    }
}

@Composable
private fun LessonRow(row: Row, modifier: Modifier) {
    Row(
        modifier.fillMaxWidth().heightIn(min = 64.dp).padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // Large text moves the reading under the character, which then needs the whole width.
        FlowRow(
            Modifier.weight(1f),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            Text(hanzi(row.spelling), style = MaterialTheme.typography.headlineLarge, modifier = Modifier.defaultMinSize(minWidth = 40.dp))
            Column {
                row.readings.forEach {
                    Text(it.pinyin, style = MaterialTheme.typography.titleLarge.copy(fontFamily = FontFamily.Serif))
                    Text(
                        it.meanings.joinToString("; "),
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

/** A symbol, headline and explanation in the middle of the space, scrolling once large text no longer fits. */
@Composable
fun CenteredMessage(icon: Painter, title: String, detail: String, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxSize().verticalScroll(rememberScrollState()), Alignment.Center) {
        Column(Modifier.padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(icon, null, Modifier.padding(bottom = 8.dp).size(40.dp), MaterialTheme.colorScheme.onSurfaceVariant)
            Text(hanzi(title), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center)
            Text(hanzi(detail), color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
        }
    }
}
