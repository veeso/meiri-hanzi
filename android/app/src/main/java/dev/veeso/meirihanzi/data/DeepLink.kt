// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.data

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri

/** The link that widgets and the reminder open. It resets the app to Today. */
val TODAY: Uri = Uri.parse("meirihanzi://today")

/** Addressed to this app only, so that no other app can receive it. */
fun todayLink(context: Context): Intent = Intent(Intent.ACTION_VIEW, TODAY)
    .setPackage(context.packageName)
    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)

fun todayIntent(context: Context): PendingIntent = PendingIntent.getActivity(
    context,
    0,
    todayLink(context),
    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
)
