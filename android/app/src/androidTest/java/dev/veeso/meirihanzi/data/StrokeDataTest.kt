// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.data

import android.graphics.RectF
import android.util.JsonReader
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import dev.veeso.meirihanzi.feature.lesson.Stroke
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class StrokeDataTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    /**
     * The lookup must agree with the published file, which Settings exports. The limit is far above what small
     * reads need and far below 3,000 scans of that file.
     */
    @Test fun everyCharacterMatchesThePublishedFile() = runBlocking {
        val outlines = mutableMapOf<String, List<String>>()
        val medians = mutableMapOf<String, List<List<Float>>>()
        JsonReader(context.assets.open("strokes.json").bufferedReader()).use { reader ->
            reader.beginObject()
            while (reader.hasNext()) {
                when (reader.nextName()) {
                    "strokes" -> reader.entries(outlines) { list { nextString() } }
                    "medians" -> reader.entries(medians) { list { list { list { nextDouble().toFloat() } }.flatten() } }
                    else -> reader.skipValue()
                }
            }
        }
        assertTrue(outlines.size > 3_000)
        withTimeout(60_000) {
            outlines.forEach { (character, expected) ->
                val found = StrokeData.strokes(context, character)
                assertEquals(character, expected, found?.outlines)
                assertEquals(character, medians[character], found?.medians?.map { it.toList() })
            }
        }
    }

    @Test fun unknownCharactersHaveNoStrokes() = runBlocking {
        // A block with other characters, one with none, and a word.
        listOf("㐀", "A", "银行", "").forEach { assertNull(it, StrokeData.strokes(context, it)) }
    }

    @Test fun strokeIsRevealedAlongItsMedian() {
        // Published with Y pointing up: a bar from x = 100 to 900, written from left to right.
        val bar = CharacterStrokes(
            listOf("M 100 400 L 900 400 L 900 500 L 100 500 Z"),
            listOf(floatArrayOf(100f, 450f, 900f, 450f)),
        )
        val stroke = Stroke.parse(bar).single()
        assertTrue(stroke.revealed(0.0).isEmpty)
        val half = RectF().also { stroke.revealed(0.5).computeBounds(it, true) }
        assertEquals(100f, half.left, 2f)
        assertEquals(500f, half.right, 5f)
        assertEquals(400f, half.top, 2f)
        assertEquals(500f, half.bottom, 2f)
        val full = RectF().also { stroke.revealed(1.0).computeBounds(it, true) }
        assertEquals(RectF(100f, 400f, 900f, 500f), full)
    }

    @Test fun oneBrokenStrokeDiscardsTheDiagram() {
        val bar = "M 100 400 L 900 400 L 900 500 L 100 500 Z"
        val median = floatArrayOf(100f, 450f, 900f, 450f)
        // An unknown command, and a median nowhere near its outline.
        assertTrue(Stroke.parse(CharacterStrokes(listOf(bar, "X 1 2"), listOf(median, median))).isEmpty())
        assertTrue(Stroke.parse(CharacterStrokes(listOf(bar), listOf(floatArrayOf(100f, 50f, 900f, 50f)))).isEmpty())
    }

    private fun <T> JsonReader.entries(into: MutableMap<String, T>, value: JsonReader.() -> T) {
        beginObject()
        while (hasNext()) into[nextName()] = value()
        endObject()
    }

    private fun <T> JsonReader.list(item: JsonReader.() -> T): List<T> = buildList {
        beginArray()
        while (hasNext()) add(item())
        endArray()
    }
}
