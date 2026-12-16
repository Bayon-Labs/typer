package com.chhunly.typer.app

import android.provider.Settings
import androidx.annotation.DrawableRes
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.chhunly.typer.R
import kotlinx.coroutines.launch

/** A Keyboard screenshot (720 x 468, taken from the Keyboard itself) and the ring round what to look at, in fractions. */
private class Shot(@DrawableRes val image: Int, val ring: Rect)

/** One per tour page, in Copy.tour's order: the yellow word, the space bar, the count, កខគ, the ខ key. */
private val tourShots = listOf(
    Shot(R.drawable.onboard_compose, Rect(0.011f, 0.017f, 0.686f, 0.175f)),
    Shot(R.drawable.onboard_compose, Rect(0.347f, 0.803f, 0.750f, 0.961f)),
    Shot(R.drawable.onboard_compose, Rect(0.703f, 0.017f, 0.836f, 0.175f)),
    Shot(R.drawable.onboard_idle, Rect(0.833f, 0.017f, 0.986f, 0.175f)),
    Shot(R.drawable.onboard_idle, Rect(0.250f, 0.803f, 0.333f, 0.961f)),
)

/** First open, as on iOS: welcome, the tour, add the keyboard, try it. Then [done] and the home screen for good. */
@Composable
fun OnboardingScreen(khmer: Boolean, onKhmerChange: (Boolean) -> Unit, done: () -> Unit) {
    val copy = if (khmer) Copy.khmer else Copy.english
    val last = tourShots.size + 2
    val pager = rememberPagerState { last + 1 }
    val scope = rememberCoroutineScope()
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).systemBarsPadding().imePadding()) {
        Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 12.dp)) {
            Spacer(Modifier.weight(1f))
            LanguageSwitch(khmer, copy, onKhmerChange, onYellow = false)
        }
        HorizontalPager(pager, Modifier.weight(1f).fillMaxWidth(), verticalAlignment = Alignment.Top) { page ->
            when (page) {
                0 -> Welcome(copy)
                in 1..tourShots.size -> TourPage(page - 1, copy)
                last - 1 -> Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 16.dp)) {
                    Txt(copy.addKeyboard, 28, weight = FontWeight.Bold, modifier = Modifier.padding(bottom = 18.dp))
                    SetupSteps(copy)
                }
                else -> Column(Modifier.fillMaxSize().padding(horizontal = 20.dp, vertical = 16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    Txt(copy.tryTitle, 28, weight = FontWeight.Bold)
                    Txt(copy.tryDetail, 15, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    TryField(copy, khmer)
                }
            }
        }
        PagerDots(pager)
        YellowButton(if (pager.currentPage < last) copy.next else copy.start, Modifier.padding(start = 20.dp, end = 20.dp, bottom = 16.dp)) {
            if (pager.currentPage < last) scope.launch { pager.animateScrollToPage(pager.currentPage + 1) } else done()
        }
    }
}

/** The tour again, from the home screen's Features: Next, then Done closes it. */
@Composable
fun FeatureCarousel(copy: Copy, close: () -> Unit) {
    val pager = rememberPagerState { tourShots.size }
    val scope = rememberCoroutineScope()
    Column {
        HorizontalPager(pager, Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) { TourPage(it, copy) }
        PagerDots(pager)
        YellowButton(if (pager.currentPage < tourShots.size - 1) copy.next else copy.done, Modifier.padding(horizontal = 20.dp, vertical = 12.dp)) {
            if (pager.currentPage < tourShots.size - 1) scope.launch { pager.animateScrollToPage(pager.currentPage + 1) } else close()
        }
    }
}

@Composable
private fun Welcome(copy: Copy) {
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Column(Modifier.fillMaxSize().padding(horizontal = 28.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
        Spacer(Modifier.weight(1f))
        Box(
            Modifier.size(88.dp).clip(RoundedCornerShape(22.dp)).background(TyperInk)
                .border(1.dp, muted.copy(alpha = 0.5f), RoundedCornerShape(22.dp)),  // the ink logo, outlined off the dark page
            contentAlignment = Alignment.Center,
        ) { Txt("ស", 56, color = TyperCream, khmerLine = 1.3f) }
        Txt(copy.welcome, 17, weight = FontWeight.SemiBold, color = muted)
        Txt("សរសេរ", 52, weight = FontWeight.Bold, khmerLine = 1.4f)
        Txt(copy.tagline, 22, weight = FontWeight.Medium)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Chip("knhom tov", MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f), MaterialTheme.colorScheme.onSurface, FontFamily.Monospace)
            Txt("→", 15, weight = FontWeight.Bold, color = muted)
            Chip("ខ្ញុំទៅ", TyperYellow, TyperInk)
        }
        Spacer(Modifier.weight(2f))
    }
}

@Composable
private fun Chip(text: String, background: Color, color: Color, family: FontFamily = KantumruyPro) {
    Box(Modifier.heightIn(min = 34.dp).clip(RoundedCornerShape(8.dp)).background(background).padding(horizontal = 10.dp), contentAlignment = Alignment.Center) {
        Txt(text, 18, weight = FontWeight.SemiBold, color = color, family = family, khmerLine = 1.3f)
    }
}

/** Title, a line or two, and the Keyboard as a card with a pulsing yellow ring on what to look at. */
@Composable
private fun TourPage(index: Int, copy: Copy) {
    val shot = tourShots[index]
    val context = LocalContext.current
    val still = remember { animationsOff(context) }
    val pulse by rememberInfiniteTransition(label = "ring").animateFloat(
        0f, if (still) 0f else 1f, infiniteRepeatable(tween(900), RepeatMode.Reverse), label = "pulse",
    )
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Column(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Txt(copy.tour[index].title, 28, weight = FontWeight.Bold)
        Txt(copy.tour[index].detail, 17, color = muted)
        Column(
            Modifier.padding(top = 10.dp).fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(KeyboardGrey)
                .border(1.dp, muted.copy(alpha = 0.4f), RoundedCornerShape(18.dp))
                .clearAndSetSemantics { },  // decorative: the text above says it
        ) {
            if (index == 0) {  // the field above the Keyboard: what was typed, marked as it is while composing
                Row(
                    Modifier.padding(start = 10.dp, end = 10.dp, top = 10.dp).fillMaxWidth().height(44.dp)
                        .clip(RoundedCornerShape(10.dp)).background(Color(0xFF3D3D3D)).padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    androidx.compose.material3.Text("knhom tov", color = Color.White, textDecoration = TextDecoration.Underline, fontFamily = KantumruyPro)
                    Box(Modifier.padding(start = 1.dp).width(2.dp).height(22.dp).background(TyperYellow))
                }
            }
            Image(
                painterResource(shot.image), null,
                Modifier.padding(6.dp).fillMaxWidth().aspectRatio(720f / 468f).drawWithContent {
                    drawContent()
                    val r = shot.ring
                    val pad = 4.dp.toPx()
                    val tl = Offset(r.left * size.width - pad, r.top * size.height - pad)
                    val box = Size(r.width * size.width + 2 * pad, r.height * size.height + 2 * pad)
                    scale(1f + 0.05f * pulse, Offset(tl.x + box.width / 2, tl.y + box.height / 2)) {
                        drawRoundRect(TyperYellow.copy(alpha = 1f - 0.35f * pulse), tl, box, CornerRadius(10.dp.toPx()), Stroke(3.dp.toPx()))
                    }
                },
            )
        }
    }
}

/** The Keyboard's own background round the shot, so the rounded corners cut that and never the edge keys. */
private val KeyboardGrey = Color(0xFF1D1C1A)

private fun animationsOff(context: android.content.Context): Boolean =
    Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f

@Composable
private fun PagerDots(pager: PagerState) {
    Row(Modifier.fillMaxWidth().padding(vertical = 12.dp).clearAndSetSemantics { }, horizontalArrangement = Arrangement.Center) {
        repeat(pager.pageCount) { i ->
            Box(
                Modifier.padding(horizontal = 4.dp).size(8.dp).clip(CircleShape)
                    .background(if (i == pager.currentPage) TyperYellow else MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.4f)),
            )
        }
    }
}

/** The tour's full-width yellow capsule: Next, Start, Done. */
@Composable
fun YellowButton(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Box(
        modifier.fillMaxWidth().height(56.dp).clip(CircleShape).background(TyperYellow)
            .testTag("tour-next").clickable(role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center,
    ) { Txt(text, 18, weight = FontWeight.Bold, color = TyperInk, khmerLine = 1.3f) }
}
