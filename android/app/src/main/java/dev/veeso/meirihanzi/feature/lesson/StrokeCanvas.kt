// SPDX-License-Identifier: MPL-2.0

package dev.veeso.meirihanzi.feature.lesson

import android.provider.Settings
import androidx.activity.compose.LocalActivity
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.Button
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asComposePath
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke as Line
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import androidx.lifecycle.compose.LifecycleStartEffect
import dev.veeso.meirihanzi.R
import dev.veeso.meirihanzi.data.StrokeData
import dev.veeso.meirihanzi.data.StrokeSpeed
import dev.veeso.meirihanzi.theme.Vermilion
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** The practice square with its playback or writing controls. */
@Composable
internal fun StrokePlayer(
    character: String,
    width: Dp,
    speed: StrokeSpeed,
    autoPlay: Boolean,
    session: LessonSession,
    active: Boolean,
) {
    val context = LocalContext.current
    val reduceMotion = rememberReducedMotion()
    val automatic = autoPlay && !reduceMotion
    LaunchedEffect(session, character, automatic) {
        // A page that has yet to start follows the latest choice.
        if (session.strokes != null && !session.waiting) return@LaunchedEffect
        val data = StrokeData.strokes(context, character)
        val strokes = withContext(Dispatchers.Default) { data?.let(Stroke::parse).orEmpty() }
        session.playback = Playback(strokes.size).apply {
            discrete = reduceMotion
            if (automatic) play()
        }
        session.waiting = automatic
        session.strokes = strokes
    }
    val strokes = session.strokes
    val playback = session.playback
    val practice = session.practice
    if (strokes.isNullOrEmpty() || playback == null) {
        PracticeSquare(Modifier.widthIn(max = width)) { CharacterText(character, width) }
        if (strokes == null) ControlsSpace(width) else Text("Stroke order unavailable")
        return
    }
    SideEffect {
        playback.secondsPerStroke = speed.secondsPerStroke
        playback.discrete = reduceMotion
        // A History page waits at its first stroke until the learner settles on it, and stops once they leave.
        if (!active) {
            playback.pause()
        } else if (session.waiting) {
            session.waiting = false
            playback.play()
        }
    }
    PauseWhenHidden(playback)
    LaunchedEffect(playback, playback.playing) {
        var last = withFrameNanos { it }
        while (playback.playing) {
            withFrameNanos {
                playback.advance((it - last) / 1e9)
                last = it
            }
        }
    }
    PracticeSquare(Modifier.widthIn(max = width).clipToBounds()) {
        StrokeCanvas(character, strokes, playback, practice, session.showGuides)
        if (practice != null) {
            // A restart gives the writing surface a clean slate.
            key(session.restarts) { WritingSurface(practice, strokes.size, reduceMotion) }
        }
    }
    if (practice == null) {
        PlaybackControls(playback, strokes.size, width) {
            playback.pause()
            session.showGuides = true
            session.practice = Practice(strokes.map { it.median })
        }
    } else {
        PracticeControls(session, practice, strokes.size, width)
    }
}

@Composable
private fun PauseWhenHidden(playback: Playback) {
    val activity = LocalActivity.current
    // Rotating recreates the screen without leaving the lesson.
    LifecycleStartEffect(playback) {
        onStopOrDispose { if (activity?.isChangingConfigurations != true) playback.pause() }
    }
}

/** Android's "Remove animations" turns the animator scale off. */
@Composable
private fun rememberReducedMotion(): Boolean {
    val resolver = LocalContext.current.contentResolver
    fun read() = Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    var reduced by remember { mutableStateOf(read()) }
    LifecycleResumeEffect(resolver) {
        reduced = read()
        onPauseOrDispose {}
    }
    return reduced
}

@Composable
private fun StrokeCanvas(
    character: String,
    strokes: List<Stroke>,
    playback: Playback,
    practice: Practice?,
    showGuides: Boolean,
) {
    val ink = MaterialTheme.colorScheme.onSurface
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    val faint = muted.copy(alpha = 0.14f)
    Canvas(
        Modifier
            .fillMaxSize()
            .testTag("character")
            .semantics { text = AnnotatedString(character) },
    ) {
        scale(size.width / 1024, size.height / 1024, pivot = Offset.Zero) {
            strokes.forEachIndexed { index, stroke ->
                val outline = stroke.outline.asComposePath()
                when {
                    practice != null -> when {
                        index < practice.written -> drawPath(outline, ink)
                        // Only the next stroke, edged so that it stands out on its own.
                        showGuides && index == practice.written -> guide(outline, faint, muted.copy(alpha = 0.7f))
                    }
                    index < playback.shown -> drawPath(outline, if (index == playback.highlighted) Vermilion else ink)
                    index == playback.shown && playback.progress > 0 -> {
                        drawPath(outline, faint)
                        drawPath(stroke.revealed(playback.progress).asComposePath(), Vermilion)
                    }
                    else -> drawPath(outline, faint)
                }
            }
        }
    }
}

private fun DrawScope.guide(outline: Path, fill: Color, edge: Color) {
    drawPath(outline, fill)
    drawPath(outline, edge, style = Line(width = 6f))
}

/** Takes one trace at a time over the square and shows what happens to it. */
@Composable
private fun WritingSurface(practice: Practice, total: Int, reduceMotion: Boolean) {
    var trace by remember { mutableStateOf(emptyList<Point>()) }
    var miss by remember { mutableStateOf(emptyList<Point>()) }
    var misses by remember { mutableIntStateOf(0) }
    val fade = remember { Animatable(0f) }
    val pulse = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()
    val haptics = LocalHapticFeedback.current
    val view = LocalView.current

    fun announce(message: String) {
        @Suppress("DEPRECATION")
        view.announceForAccessibility(message)
    }

    fun submit(points: List<Point>) {
        if (practice.submit(points)) {
            if (practice.complete) {
                announce("Complete, $total of $total ${noun(total)}")
                if (!reduceMotion) {
                    scope.launch {
                        pulse.animateTo(1f, tween(250))
                        pulse.animateTo(0f, tween(250))
                    }
                }
            }
        } else {
            misses += 1
            haptics.performHapticFeedback(HapticFeedbackType.Reject)
            announce("Try again")
            miss = if (reduceMotion) emptyList() else points
        }
    }

    LaunchedEffect(misses) {
        if (misses > 0) {
            fade.snapTo(1f)
            fade.animateTo(0f, tween(250))
        }
    }

    Canvas(
        Modifier
            .fillMaxSize()
            .testTag("writing")
            .pointerInput(practice) {
                awaitEachGesture {
                    val down = awaitFirstDown(requireUnconsumed = false)
                    // Consumed, so that no scroll view or pager moves under the finger, finished or not.
                    down.consume()
                    val writing = !practice.complete
                    val unit = 1024.0 / size.width
                    fun at(x: Float, y: Float) = Point(x * unit, y * unit)
                    miss = emptyList()
                    if (writing) trace = listOf(at(down.position.x, down.position.y))
                    while (true) {
                        val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id } ?: break
                        val taken = change.isConsumed
                        change.consume()
                        // The system took the touch over, so the trace no longer counts.
                        if (taken) break
                        if (writing) trace = trace + at(change.position.x, change.position.y)
                        if (!change.pressed) {
                            if (writing) submit(trace)
                            break
                        }
                    }
                    trace = emptyList()
                }
            },
    ) {
        val pen = Line(width = size.width * 36 / 1024, cap = StrokeCap.Round, join = StrokeJoin.Round)
        fun line(points: List<Point>, alpha: Float) {
            if (points.isEmpty()) return
            val path = Path()
            points.forEachIndexed { index, point ->
                val x = (point.x * size.width / 1024).toFloat()
                val y = (point.y * size.width / 1024).toFloat()
                if (index == 0) path.moveTo(x, y) else path.lineTo(x, y)
            }
            drawPath(path, Vermilion, alpha = alpha, style = pen)
        }
        line(miss, fade.value)
        line(trace, 1f)
        if (pulse.value > 0) drawRect(Vermilion, alpha = pulse.value, style = Line(width = 4.dp.toPx()))
    }
}

private fun noun(total: Int) = if (total == 1) "stroke" else "strokes"

/** The room the playback controls will take, so that the lesson below stays put once the strokes load. */
@Composable
private fun ControlsSpace(width: Dp) {
    Column(
        Modifier.alpha(0f).clearAndSetSemantics {},
        verticalArrangement = Arrangement.spacedBy(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        PlaybackControls(remember { Playback(0) }, 0, width) {}
    }
}

@Composable
private fun PlaybackControls(playback: Playback, total: Int, width: Dp, onPractice: () -> Unit) {
    // The position changes on every frame, these only from stroke to stroke.
    val current by remember(playback) { derivedStateOf { playback.current } }
    val canStepBackward by remember(playback) { derivedStateOf { playback.canStepBackward } }
    val complete by remember(playback) { derivedStateOf { playback.complete } }
    Text("Stroke $current of $total", style = MaterialTheme.typography.titleSmall)
    Row(
        horizontalArrangement = Arrangement.spacedBy(24.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconButton(playback::previous, Modifier.size(48.dp), enabled = canStepBackward) {
            Icon(painterResource(R.drawable.ic_previous), "Previous stroke")
        }
        FilledIconButton({ if (playback.playing) playback.pause() else playback.play() }, Modifier.size(56.dp)) {
            when {
                playback.playing -> Icon(painterResource(R.drawable.ic_pause), "Pause")
                complete -> Icon(Icons.Filled.Refresh, "Replay stroke order")
                else -> Icon(Icons.Filled.PlayArrow, "Play stroke order")
            }
        }
        IconButton(playback::next, Modifier.size(48.dp), enabled = !complete) {
            Icon(painterResource(R.drawable.ic_next), "Next stroke")
        }
    }
    Button(onPractice, Modifier.widthIn(max = width).fillMaxWidth().heightIn(min = 48.dp)) {
        Icon(Icons.Filled.Edit, null)
        Spacer(Modifier.width(8.dp))
        Text("Practice writing")
    }
}

@Composable
private fun PracticeControls(session: LessonSession, practice: Practice, total: Int, width: Dp) {
    Row(
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (practice.complete) Icon(Icons.Filled.Check, null, tint = Vermilion)
        Text(
            if (practice.complete) {
                "Complete · $total of $total ${noun(total)}"
            } else {
                "${practice.written} of $total ${noun(total)} written"
            },
            style = MaterialTheme.typography.titleSmall,
            modifier = Modifier.testTag("practiceCount").semantics { liveRegion = LiveRegionMode.Polite },
        )
    }
    Row(
        Modifier
            .widthIn(max = width)
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .toggleable(session.showGuides, role = Role.Switch) { session.showGuides = it },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text("Show guides", Modifier.weight(1f))
        Switch(session.showGuides, onCheckedChange = null)
    }
    // Large text stacks the buttons rather than truncating them.
    FlowRow(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        OutlinedButton(
            {
                practice.restart()
                session.restarts += 1
            },
            Modifier.heightIn(min = 48.dp),
        ) { Text("Restart") }
        Button({ session.practice = null }, Modifier.heightIn(min = 48.dp)) { Text("Done") }
    }
}
