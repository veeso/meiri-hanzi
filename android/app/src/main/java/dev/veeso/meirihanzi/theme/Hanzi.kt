// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.theme

import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.intl.LocaleList

/** Hanzi with their punctuation. */
private val hanzi = Regex("""[\p{IsHan}\u3000-\u303F\uFF00-\uFFEF]+""")

private val chinese = SpanStyle(localeList = LocaleList("zh-Hans-CN"))

/**
 * [text] with its Hanzi marked as simplified Chinese. Android otherwise picks their shapes by the device's
 * languages, which with Japanese among them can be Japanese ones. The rest keeps the device's locale.
 */
fun hanzi(text: String): AnnotatedString = buildAnnotatedString {
    append(text)
    hanzi.findAll(text).forEach { addStyle(chinese, it.range.first, it.range.last + 1) }
}
