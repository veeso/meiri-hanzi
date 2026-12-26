// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min

/** A position in the canvas's 1024-unit square, Y pointing down. */
data class Point(val x: Double, val y: Double)

/** One attempt at writing a character from memory, a stroke at a time. Matches `WritingPractice.swift`. */
class Practice(private val medians: List<List<Point>>) {
    var written by mutableIntStateOf(0)
        private set

    val complete: Boolean get() = written == medians.size

    /** Accepts [trace] if it follows the next stroke. */
    fun submit(trace: List<Point>): Boolean {
        if (complete || !matches(trace)) return false
        written += 1
        return true
    }

    fun restart() {
        written = 0
    }

    /**
     * Compares a trace with the next median where each lies. The limits allow for a fingertip, which
     * lands tens of units off and overshoots.
     */
    private fun matches(points: List<Point>): Boolean {
        if (points.any { !it.x.isFinite() || !it.y.isFinite() }) return false
        val trace = withoutRepeats(points)
        val reference = withoutRepeats(medians[written])
        val drawn = length(trace)
        val expected = length(reference)
        // A dot is only a few points long on screen, but a jittering tap is shorter still.
        if (expected <= 0 || drawn < max(0.6 * expected - 20, 25.0) || drawn > 1.6 * expected + 60) return false

        val a = resample(trace)
        val b = resample(reference)
        val mean = meanDistance(a, b)
        if (distance(a.first(), b.first()) > 170 || distance(a.last(), b.last()) > 170 || mean > 110) return false

        // Where the stroke turns, the trace has to turn the same way. A Z turns both ways about
        // equally, so look for the turn on the median's side only.
        val turn = bends(b).maxByOrNull { abs(it) } ?: 0.0
        if (abs(turn) > 60 && bends(a).none { it / turn >= 0.4 }) return false

        // Within 60 degrees on average. Short strokes pass the distance limits at any angle, and the
        // average keeps a hook's short return from deciding.
        val agreement = directions(a).zip(directions(b)).sumOf { (u, v) -> u.x * v.x + u.y * v.y }
        if (agreement < 0.5 * (a.size - 1)) return false

        // Limits this wide reach neighboring strokes, so none of those may fit clearly better.
        return medians.indices.all { index ->
            index == written || meanDistance(a, resample(withoutRepeats(medians[index]))) >= mean - 25
        }
    }

    private companion object {
        const val SAMPLES = 25

        fun distance(a: Point, b: Point) = hypot(b.x - a.x, b.y - a.y)

        fun meanDistance(a: List<Point>, b: List<Point>) =
            a.zip(b).sumOf { (p, q) -> distance(p, q) } / a.size

        /** Signed distances of the points from the straight line between the ends. */
        fun bends(points: List<Point>): List<Double> {
            val start = points.first()
            val end = points.last()
            val span = distance(start, end)
            if (span <= 0) return emptyList()
            return points.map { ((it.x - start.x) * (end.y - start.y) - (it.y - start.y) * (end.x - start.x)) / span }
        }

        fun withoutRepeats(points: List<Point>): List<Point> =
            points.filterIndexed { index, point -> index == 0 || point != points[index - 1] }

        fun length(points: List<Point>) = points.zipWithNext().sumOf { (a, b) -> distance(a, b) }

        /** Places [SAMPLES] points at equal arc lengths, keeping both endpoints. */
        fun resample(points: List<Point>): List<Point> {
            val step = length(points) / (SAMPLES - 1)
            var segment = 0
            var travelled = 0.0
            val result = List(SAMPLES - 1) { index ->
                val target = index * step
                while (segment < points.size - 2 && travelled + distance(points[segment], points[segment + 1]) < target) {
                    travelled += distance(points[segment], points[segment + 1])
                    segment += 1
                }
                val a = points[segment]
                val b = points[segment + 1]
                val share = min(1.0, (target - travelled) / distance(a, b))
                Point(a.x + (b.x - a.x) * share, a.y + (b.y - a.y) * share)
            }
            return result + points.last()
        }

        /** Unit vectors between neighbors, or zero where they coincide. */
        fun directions(points: List<Point>): List<Point> = points.zipWithNext { a, b ->
            val size = distance(a, b)
            if (size > 0) Point((b.x - a.x) / size, (b.y - a.y) / size) else Point(0.0, 0.0)
        }
    }
}
