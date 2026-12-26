// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import android.graphics.Matrix
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Region
import dev.veeso.meirihanzi.data.CharacterStrokes
import dev.veeso.meirihanzi.data.StrokeData
import kotlin.math.ceil
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

private const val MAX_STATIONS = 128
private const val STATION_SPACING = 24.0

/** An outline paired with the median a pen follows to draw it, in the 1024-unit square with Y pointing down. */
class Stroke private constructor(
    val outline: Path,
    val median: List<Point>,
    private val stations: List<Point>,
) {
    /** Reveals each pen station's part of the outline with a flat front, as `StrokeReveal.swift` does. */
    private class Slice(val ink: Path, val inverse: Matrix, val bounds: RectF)

    // Cell construction is quadratic in the station count, so only a stroke that animates pays for it.
    private val slices: List<Slice> by lazy { slices() }

    /** The ink drawn when the pen has covered [progress] of the stroke. */
    fun revealed(progress: Double): Path {
        if (progress >= 1) return outline
        var distance = slices.sumOf { it.bounds.width().toDouble() }.toFloat() * progress.toFloat()
        val result = Path()
        for (slice in slices) {
            if (distance <= 0) break
            val part = if (distance >= slice.bounds.width()) {
                slice.ink
            } else {
                val front = Path().apply {
                    addRect(
                        slice.bounds.left - 1, slice.bounds.top - 1,
                        slice.bounds.left + distance, slice.bounds.bottom + 1,
                        Path.Direction.CW,
                    )
                }
                Path(slice.ink).apply { op(front, Path.Op.INTERSECT) }
            }
            result.addPath(part, slice.inverse)
            distance -= slice.bounds.width()
        }
        return result
    }

    private fun slices(): List<Slice> {
        val bounds = bounds(outline).apply { inset(-1f, -1f) }
        val corners = listOf(
            Point(bounds.left.toDouble(), bounds.top.toDouble()),
            Point(bounds.right.toDouble(), bounds.top.toDouble()),
            Point(bounds.right.toDouble(), bounds.bottom.toDouble()),
            Point(bounds.left.toDouble(), bounds.bottom.toDouble()),
        )
        return stations.indices.mapNotNull { index ->
            val station = stations[index]
            var cell = corners
            // Assign ink to its nearest station in space, but reveal the cells in pen order. A returning
            // leg cannot borrow an earlier front.
            for ((otherIndex, other) in stations.withIndex()) {
                if (otherIndex == index) continue
                if (other == station) {
                    if (otherIndex < index) return@mapNotNull null
                    continue
                }
                cell = clip(cell, station, other)
                if (cell.isEmpty()) return@mapNotNull null
            }
            val region = Path().apply {
                moveTo(cell[0].x.toFloat(), cell[0].y.toFloat())
                cell.drop(1).forEach { lineTo(it.x.toFloat(), it.y.toFloat()) }
                close()
            }
            val before = stations[max(index - 1, 0)]
            val after = stations[min(index + 1, stations.lastIndex)]
            val dx = after.x - before.x
            val dy = after.y - before.y
            val magnitude = hypot(dx, dy)
            val axis = Matrix()
            if (magnitude > 0) {
                val x = (dx / magnitude).toFloat()
                val y = (dy / magnitude).toFloat()
                axis.setValues(floatArrayOf(x, y, 0f, -y, x, 0f, 0f, 0f, 1f))
            }
            val ink = Path(outline)
            if (!ink.op(region, Path.Op.INTERSECT) || ink.isEmpty) return@mapNotNull null
            ink.transform(axis)
            val inverse = Matrix().also { axis.invert(it) }
            Slice(ink, inverse, bounds(ink))
        }
    }

    companion object {
        /** No strokes unless every outline and median is usable, so that a corrupt entry shows as text. */
        fun parse(data: CharacterStrokes): List<Stroke> {
            val strokes = data.outlines.zip(data.medians).mapNotNull { (outline, median) -> stroke(outline, median) }
            return if (strokes.size == data.outlines.size) strokes else emptyList()
        }

        private fun stroke(outline: String, median: FloatArray): Stroke? {
            val path = StrokeData.outline(outline) ?: return null
            // Medians use the same upward-positive Y as outlines.
            val points = List(median.size / 2) { Point(median[2 * it].toDouble(), 900.0 - median[2 * it + 1]) }
            if (points.any { it.x !in 0.0..1024.0 || it.y !in 0.0..1024.0 }) return null
            val stations = stations(points) ?: return null
            // A median detached from its outline would reveal nothing.
            val clip = Region()
            bounds(path).run { clip.set(left.toInt() - 1, top.toInt() - 1, right.toInt() + 1, bottom.toInt() + 1) }
            val ink = Region().apply { setPath(path, clip) }
            if (stations.none { ink.contains(it.x.roundToInt(), it.y.roundToInt()) }) return null
            return Stroke(path, points, stations)
        }

        /** Points close along the whole median, not just at its sparsely spaced vertices. */
        private fun stations(median: List<Point>): List<Point>? {
            val stations = median.take(1).toMutableList()
            for ((start, end) in median.zipWithNext()) {
                if (start == end) continue
                val dx = end.x - start.x
                val dy = end.y - start.y
                val steps = max(1, ceil(hypot(dx, dy) / STATION_SPACING).toInt())
                if (steps > MAX_STATIONS - stations.size) return null
                for (step in 1..steps) {
                    val t = step.toDouble() / steps
                    stations += if (step == steps) end else Point(start.x + t * dx, start.y + t * dy)
                }
            }
            return stations.takeIf { it.size > 1 }
        }

        private fun bounds(path: Path) = RectF().also { path.computeBounds(it, true) }

        /** Clips a convex cell against the perpendicular bisector of two stations. */
        private fun clip(cell: List<Point>, station: Point, other: Point): List<Point> {
            val dx = other.x - station.x
            val dy = other.y - station.y
            val midX = (station.x + other.x) / 2
            val midY = (station.y + other.y) / 2
            fun side(p: Point) = (p.x - midX) * dx + (p.y - midY) * dy
            var previous = cell.lastOrNull() ?: return emptyList()
            var previousSide = side(previous)
            val result = mutableListOf<Point>()
            for (point in cell) {
                val side = side(point)
                if ((side > 0) != (previousSide > 0)) {
                    val t = previousSide / (previousSide - side)
                    result += Point(previous.x + t * (point.x - previous.x), previous.y + t * (point.y - previous.y))
                }
                if (side <= 0) result += point
                previous = point
                previousSide = side
            }
            return result
        }
    }
}
