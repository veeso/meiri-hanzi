// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.review

import android.app.Activity
import com.google.android.play.core.review.ReviewManagerFactory

private var claimed = false

/** True only the first time in this process, so a recreated activity does not count again. Main thread only. */
internal fun claimLaunch(): Boolean = !claimed.also { claimed = true }

/**
 * Asks Google Play for its review card. Play decides whether it appears and never says, so failure and
 * completion are ignored. Nothing launches once [stillVisible] turns false.
 */
internal fun requestReview(activity: Activity, stillVisible: () -> Boolean) {
    val manager = ReviewManagerFactory.create(activity)
    manager.requestReviewFlow().addOnSuccessListener(activity) { info ->
        if (stillVisible()) manager.launchReviewFlow(activity, info)
    }
}
