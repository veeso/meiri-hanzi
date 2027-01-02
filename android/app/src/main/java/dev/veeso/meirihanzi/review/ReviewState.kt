// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.review

private const val LAUNCH_DAYS = 5
private const val COOLDOWN_DAYS = 120

/**
 * Decides when a launch asks for a store review: on the fifth day the app was opened, then only on
 * another version at least 120 days after the last attempt. Matches `ReviewState.swift`.
 */
internal data class ReviewState(
    /** Distinct launch days, up to five. */
    val count: Int = 0,
    /** The latest counted day, and from the fifth the day of the last attempt. */
    val day: Long? = null,
    /** The version of the last attempt. */
    val version: String? = null,
) {
    /** The state after a launch on [today], and whether to ask for a review. */
    fun launch(today: Long, current: String): Pair<ReviewState, Boolean> {
        if (current.isBlank()) return this to false
        if (day != null) {
            val counts = if (count < LAUNCH_DAYS) today > day else current != version && today - day >= COOLDOWN_DAYS
            if (!counts) return this to false
        }
        val next = minOf(count + 1, LAUNCH_DAYS)
        val request = next == LAUNCH_DAYS
        return ReviewState(next, today, current.takeIf { request }) to request
    }

    companion object {
        /** Missing, malformed or inconsistent records read as fresh. */
        fun saved(count: Int?, day: Long?, version: String?): ReviewState {
            val state = ReviewState(count ?: 0, day, version)
            val consistent = day != null && when (state.count) {
                in 1..<LAUNCH_DAYS -> version == null
                LAUNCH_DAYS -> !version.isNullOrBlank()
                else -> false
            }
            return if (consistent) state else ReviewState()
        }
    }
}
