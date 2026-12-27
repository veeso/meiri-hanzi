// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.search

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Clear
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.ui.unit.dp
import dev.veeso.meirihanzi.catalog.Catalog
import dev.veeso.meirihanzi.components.CenteredMessage
import dev.veeso.meirihanzi.components.LessonList
import dev.veeso.meirihanzi.components.Row as LessonRow
import dev.veeso.meirihanzi.search.Kind
import dev.veeso.meirihanzi.search.Results
import dev.veeso.meirihanzi.search.search
import dev.veeso.meirihanzi.theme.hanzi

/**
 * Looks up Hanzi or pinyin in the whole catalog and opens a lesson without a date or collection. [query]
 * stays in memory only. A [short] window puts the results beside the field, where the keyboard leaves room.
 */
@Composable
fun Search(
    query: TextFieldValue,
    onQuery: (TextFieldValue) -> Unit,
    catalog: Catalog,
    onOpen: (String) -> Unit,
    short: Boolean,
    modifier: Modifier = Modifier,
) {
    val focus = LocalFocusManager.current
    // Text the keyboard is still composing is not a query yet: no result and no error.
    val composing = query.composition != null
    val results = remember(query.text, catalog, composing) { if (composing) null else catalog.search(query.text) }
    fun submit() {
        focus.clearFocus()
        // Only the exact spelling, listed first, opens a lesson. A suggestion never stands in for it.
        if (results?.kind == Kind.MATCH) onOpen(results.hits.first().spelling)
    }

    @Composable
    fun Field(modifier: Modifier) {
        OutlinedTextField(
            value = query,
            onValueChange = onQuery,
            modifier = modifier
                .widthIn(max = 600.dp)
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp)
                .testTag("query"),
            placeholder = { Text("Hanzi or pinyin") },
            leadingIcon = { Icon(Icons.Filled.Search, null) },
            trailingIcon = if (query.text.isEmpty()) {
                null
            } else {
                { IconButton({ onQuery(TextFieldValue()) }) { Icon(Icons.Filled.Clear, "Clear") } }
            },
            // Typed Hanzi too shows its simplified Chinese shape.
            visualTransformation = { TransformedText(hanzi(it.text), OffsetMapping.Identity) },
            singleLine = true,
            shape = RoundedCornerShape(13.dp),
            keyboardOptions = KeyboardOptions(
                capitalization = KeyboardCapitalization.None,
                autoCorrectEnabled = false,
                imeAction = ImeAction.Search,
            ),
            keyboardActions = KeyboardActions(onSearch = { if (!composing) submit() }),
        )
    }

    @Composable
    fun Found(modifier: Modifier) = Box(modifier.fillMaxSize()) {
        if (results != null) Result(results, onOpen)
    }

    if (short) {
        Row(modifier.fillMaxSize()) {
            Field(Modifier.weight(1f))
            Found(Modifier.weight(1f))
        }
    } else {
        Column(modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
            Field(Modifier)
            Found(Modifier)
        }
    }
}

@Composable
private fun Result(results: Results, onOpen: (String) -> Unit) {
    val icon = rememberVectorPainter(Icons.Filled.Search)
    when (results.kind) {
        Kind.EMPTY -> CenteredMessage(icon, "Find a character or word", "Enter simplified Hanzi or pinyin, with or without tones.")
        Kind.UNKNOWN -> CenteredMessage(icon, "No lesson for “${results.text}”", "Try another simplified Hanzi.")
        Kind.NO_RESULTS -> CenteredMessage(icon, "No results for “${results.text}”", "Try another character, word or pinyin spelling.")
        Kind.INVALID -> CenteredMessage(icon, "Enter Hanzi or pinyin", "Try 学, 学生 or xuesheng.")
        Kind.MATCH, Kind.PREFIX, Kind.PINYIN -> {
            // Returning keeps the position; new results start at the top.
            val list = rememberSaveable(results.text, saver = LazyListState.Saver) { LazyListState() }
            LessonList(results.hits.map { LessonRow(it.spelling, it.readings) }, "result", list, onOpen)
        }
    }
}
