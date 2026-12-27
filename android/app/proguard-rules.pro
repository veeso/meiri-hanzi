# SPDX-License-Identifier: MPL-2.0

# Glance finds the widgets of a class by its name and saves that name. R8 merges the two widget classes
# otherwise, which draws the wide widget with the square layout.
-keep class * extends androidx.glance.appwidget.GlanceAppWidget
