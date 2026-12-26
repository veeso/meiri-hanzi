// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.saved

import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.catalog.Reading
import dev.veeso.meirihanzi.components.CenteredMessage
import dev.veeso.meirihanzi.components.LessonList
import dev.veeso.meirihanzi.components.Row

/** The saved characters and words, newest first. Opens each lesson without a date or collection. */
@Composable
fun Saved(spellings: List<String>, catalog: Catalog, onOpen: (String) -> Unit, modifier: Modifier = Modifier) {
    // A character shows its primary reading, a word its only one. Spellings without a lesson are left out.
    val rows = remember(spellings, catalog) {
        spellings.mapNotNull { spelling ->
            catalog.lesson(spelling)?.let { Row(spelling, it.readings.take(1)) }
                ?: catalog.word(spelling)?.let { Row(spelling, listOf(Reading(it.pinyin, listOf(it.english)))) }
        }
    }
    if (rows.isEmpty()) {
        CenteredMessage(
            painterResource(R.drawable.ic_bookmark),
            "Nothing saved yet",
            "Tap the bookmark in a lesson to keep it here.",
            modifier,
        )
    } else {
        LessonList(rows, "saved", rememberLazyListState(), onOpen, modifier)
    }
}
