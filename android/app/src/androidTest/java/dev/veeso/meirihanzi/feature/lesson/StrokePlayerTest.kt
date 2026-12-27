// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import dev.veeso.meirihanzi.data.Appearance
import dev.veeso.meirihanzi.data.StrokeSpeed
import dev.veeso.meirihanzi.theme.MeiriTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class StrokePlayerTest {
    @get:Rule val ui = createComposeRule()

    @Test fun loadedStrokesDoNotMoveTheLesson() {
        val positions = positionsBelow("行", "Practice writing")
        assertEquals(1, positions.size)
    }

    @Test fun missingStrokesLeaveNoGap() {
        val positions = positionsBelow("A", "Stroke order unavailable")
        val message = ui.onNodeWithText("Stroke order unavailable").fetchSemanticsNode()
        val gap = with(ui.density) { 24.dp.toPx() }
        assertEquals(message.positionInRoot.y + message.size.height + gap, positions.last(), 1f)
    }

    /** Every distance from the top at which the content below the player was laid out, until [loaded] shows. */
    private fun positionsBelow(character: String, loaded: String): Set<Float> {
        val positions = linkedSetOf<Float>()
        val session = LessonSession()
        ui.setContent {
            MeiriTheme(Appearance.LIGHT) {
                Column(verticalArrangement = Arrangement.spacedBy(24.dp)) {
                    StrokePlayer(character, 200.dp, StrokeSpeed.NORMAL, false, session, true)
                    Text("Below", Modifier.onGloballyPositioned { positions += it.positionInRoot().y })
                }
            }
        }
        ui.waitUntil(30_000) { ui.onAllNodesWithText(loaded).fetchSemanticsNodes().isNotEmpty() }
        ui.waitForIdle()
        return positions
    }
}
