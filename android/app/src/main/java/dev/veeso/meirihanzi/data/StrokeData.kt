// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.data

import android.content.Context
import android.graphics.Path
import android.util.JsonReader
import android.util.LruCache
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** One character's Arphic outlines and pen medians, in stroke order. Y points up, as published. */
class CharacterStrokes(
    val outlines: List<String>,
    /** One median per outline, as x0, y0, x1, y1 and so on. */
    val medians: List<FloatArray>,
)

/**
 * Reads the strokes of one character at a time. The build also cuts `strokes.json` into small files of the same
 * format, so that a lesson never waits for the whole of it.
 */
object StrokeData {
    private val cache = LruCache<String, CharacterStrokes>(16)

    /** `null` when the file cannot be read or has no usable entry, which shows the character as text. */
    suspend fun strokes(context: Context, character: String): CharacterStrokes? =
        cache[character] ?: withContext(Dispatchers.IO) {
            runCatching { read(context, character) }.getOrNull()?.also { cache.put(character, it) }
        }

    /** The dated Arphic notice that travels with the outlines. */
    suspend fun notice(context: Context): String? = withContext(Dispatchers.IO) {
        runCatching {
            open(context, "strokes.json").use { reader ->
                reader.beginObject()
                while (reader.hasNext()) {
                    if (reader.nextName() == "notice") return@use reader.nextString()
                    reader.skipValue()
                }
                null
            }
        }.getOrNull()
    }

    /** Make Me a Hanzi uses absolute SVG commands with upward-positive Y. */
    fun outline(data: String): Path? {
        val tokens = data.split(' ').iterator()
        fun number(): Float? = if (tokens.hasNext()) tokens.next().toFloatOrNull() else null
        fun point(): Pair<Float, Float>? {
            val x = number() ?: return null
            val y = number() ?: return null
            return x to 900 - y
        }
        val path = Path()
        while (tokens.hasNext()) {
            when (tokens.next()) {
                "M" -> point()?.let { path.moveTo(it.first, it.second) } ?: return null
                "L" -> point()?.let { path.lineTo(it.first, it.second) } ?: return null
                "Q" -> {
                    val control = point() ?: return null
                    val end = point() ?: return null
                    path.quadTo(control.first, control.second, end.first, end.second)
                }
                "C" -> {
                    val first = point() ?: return null
                    val second = point() ?: return null
                    val end = point() ?: return null
                    path.cubicTo(first.first, first.second, second.first, second.second, end.first, end.second)
                }
                "Z" -> path.close()
                else -> return null
            }
        }
        return path.takeUnless { it.isEmpty }
    }

    private fun open(context: Context, asset: String) =
        JsonReader(context.applicationContext.assets.open(asset).bufferedReader())

    /** The file that `SplitStrokes` in `build.gradle.kts` puts [character] in. */
    private fun block(character: String) = "strokes/${(character.codePointAt(0) shr 6).toString(16)}.json"

    private fun read(context: Context, character: String): CharacterStrokes? = open(context, block(character)).use { reader ->
        var outlines: List<String>? = null
        var medians: List<FloatArray>? = null
        reader.beginObject()
        while (reader.hasNext() && medians == null) {
            when (reader.nextName()) {
                "strokes" -> reader.entry(character) { outlines = reader.list { nextString() } }
                "medians" -> reader.entry(character) { medians = reader.list { median() } }
                else -> reader.skipValue()
            }
        }
        val found = outlines ?: return@use null
        val lines = medians ?: return@use null
        if (found.isEmpty() || found.size != lines.size) null else CharacterStrokes(found, lines)
    }

    /** Reads the value under [key] of an object and skips the rest. */
    private fun JsonReader.entry(key: String, read: () -> Unit) {
        beginObject()
        while (hasNext()) {
            if (nextName() == key) read() else skipValue()
        }
        endObject()
    }

    private fun <T> JsonReader.list(item: JsonReader.() -> T): List<T> {
        val items = mutableListOf<T>()
        beginArray()
        while (hasNext()) items += item()
        endArray()
        return items
    }

    private fun JsonReader.median(): FloatArray =
        list { list { nextDouble().toFloat() }.also { require(it.size == 2) } }.flatten().toFloatArray()
}
