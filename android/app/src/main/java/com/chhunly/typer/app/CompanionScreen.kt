package com.chhunly.typer.app

import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.windowInsetsTopHeight
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.view.inputmethod.InputMethodManager
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.material3.Icon
import androidx.compose.material3.TextButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import kotlin.math.roundToInt
import androidx.compose.material3.SwitchDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.contentDataType
import androidx.compose.ui.autofill.ContentDataType
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.chhunly.typer.R
import com.chhunly.typer.ime.FontChoice
import com.chhunly.typer.ime.EngineData
import com.chhunly.typer.ime.HapticsChoice
import com.chhunly.typer.ime.KeyboardPrefs
import com.chhunly.typer.ime.ThemeChoice
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** What the phone says about Typer right now: steps 1 and 2 show these as done or not. */
private data class SetupStatus(val enabled: Boolean, val chosen: Boolean)

private fun readSetupStatus(context: Context): SetupStatus {
    val imm = context.getSystemService(InputMethodManager::class.java)
    val enabled = imm.enabledInputMethodList.any { it.packageName == context.packageName }
    val current = Settings.Secure.getString(context.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
    return SetupStatus(enabled, current?.startsWith("${context.packageName}/") == true)
}

/** The home screen's sheets: the tour again, how to add the keyboard. */
private enum class HomeSheet { FEATURES, SETUP }

@OptIn(ExperimentalComposeUiApi::class, ExperimentalMaterial3Api::class)
@Composable
fun CompanionScreen(khmer: Boolean, onKhmerChange: (Boolean) -> Unit) {
    val copy = if (khmer) Copy.khmer else Copy.english
    val status = rememberSetupStatus()
    val page = MaterialTheme.colorScheme.background
    var sheet by rememberSaveable { mutableStateOf<HomeSheet?>(null) }
    RateDialog(copy)

    // Yellow behind the top half, page colour below, so the yellow shows through any overscroll at the top.
    Box(
        Modifier
            .fillMaxSize()
            .semantics { testTagsAsResourceId = true }
            .drawBehind {
                drawRect(page)
                drawRect(TyperYellow, Offset.Zero, Size(size.width, size.height / 2))
            },
    ) {
        // The keyboard's inset is handled here, so the field can be lifted above it.
        val scroll = rememberScrollState()
        var heroHeight by remember { mutableIntStateOf(Int.MAX_VALUE) }
        Column(Modifier.fillMaxSize().imePadding().verticalScroll(scroll)) {
            Box(Modifier.onGloballyPositioned { heroHeight = it.size.height }) { Hero(copy, khmer, onKhmerChange) }
            Sheet {  // as on iOS: the tour and setup open on their own sheets, the settings stay here
                if (!status.enabled || !status.chosen) NudgeCard(copy.setupNudge) { sheet = HomeSheet.SETUP }  // Android can tell
                LinksCard(copy) { sheet = it }
                Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    SectionTitle(copy.keyboardTitle)
                    ThemeCard(copy)
                    VibrationCard(copy)
                    FontCard(copy)
                    Card {  // as iOS: the switches share one card, a divider between rows
                        Column {
                            PrefSwitch(copy.pickSpaceTitle, copy.pickSpaceDetail, KeyboardPrefs::doubleSpacePick, KeyboardPrefs::setDoubleSpacePick)
                            RowDivider()
                            PrefSwitch(copy.autoCapTitle, copy.autoCapDetail, KeyboardPrefs::autoCap, KeyboardPrefs::setAutoCap)
                            RowDivider()
                            PrefSwitch(copy.doubleSpaceTitle, copy.doubleSpaceDetail, KeyboardPrefs::doubleSpace, KeyboardPrefs::setDoubleSpace)
                            RowDivider()
                            PrefSwitch(copy.numberRowTitle, copy.numberRowDetail, KeyboardPrefs::numberRow, KeyboardPrefs::setNumberRow)
                            RowDivider()
                            PrefSwitch(copy.keySoundTitle, copy.keySoundDetail, KeyboardPrefs::keySound, KeyboardPrefs::setKeySound)
                        }
                    }
                    HeightCard(copy)
                    ResetLearningCard(copy)
                }
                PrivacyCard(copy)
                TryIt(copy, khmer)
                Credit(copy)
            }
        }
        // The status bar keeps a backdrop, like iOS's top inset: yellow over the hero, the page colour once the sheet
        // scrolls under it, so text never runs behind the clock.
        val underBar = if (scroll.value > heroHeight - 120) page else TyperYellow
        Box(Modifier.fillMaxWidth().windowInsetsTopHeight(WindowInsets.statusBars).background(underBar.copy(alpha = 0.96f)))
    }
    sheet?.let { which ->
        ModalBottomSheet(
            onDismissRequest = { sheet = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = page,
            modifier = Modifier.statusBarsPadding(),  // a tall sheet stops under the clock, as on iOS
        ) {
            when (which) {
                HomeSheet.FEATURES -> FeatureCarousel(copy) { sheet = null }
                HomeSheet.SETUP -> Column(Modifier.verticalScroll(rememberScrollState()).padding(start = 20.dp, end = 20.dp, bottom = 24.dp)) {
                    Txt(copy.addKeyboard, 28, weight = FontWeight.Bold, modifier = Modifier.padding(bottom = 18.dp))
                    SetupSteps(copy)
                }
            }
        }
    }
}

/** The steps to turn Typer on, each showing Done once the phone says so: the tour's setup page and the Setup sheet. */
@Composable
internal fun SetupSteps(copy: Copy) {
    val context = LocalContext.current
    val status = rememberSetupStatus()
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        copy.steps.forEachIndexed { i, step ->
            val done = when (i) { 0 -> status.enabled; 1 -> status.chosen; else -> null }
            StepCard(i + 1, step, done, copy.done) {
                when (i) {
                    0 -> context.startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS))
                    1 -> context.getSystemService(InputMethodManager::class.java).showInputMethodPicker()
                }
            }
        }
    }
}

/** Features and Setup, one card of rows like iOS: a yellow icon tile, the name, a chevron. */
@Composable
private fun LinksCard(copy: Copy, open: (HomeSheet) -> Unit) {
    Card {
        Column {
            LinkRow(copy.featuresTitle, "\u2726", "link-features") { open(HomeSheet.FEATURES) }
            HorizontalDivider(Modifier.padding(start = 58.dp), color = MaterialTheme.colorScheme.outlineVariant)
            LinkRow(copy.setupTitle, "\u2328", "link-setup") { open(HomeSheet.SETUP) }
        }
    }
}

@Composable
private fun LinkRow(title: String, glyph: String, tag: String, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 56.dp).testTag(tag).clickable(role = Role.Button, onClick = onClick).padding(horizontal = 14.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(30.dp).clip(RoundedCornerShape(8.dp)).background(TyperYellow), contentAlignment = Alignment.Center) {
            Txt(glyph, 16, weight = FontWeight.Bold, color = TyperInk, family = FontFamily.Default, khmerLine = 1f)
        }
        Txt(title, 17, weight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
        Txt("\u203A", 22, weight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onSurfaceVariant, family = FontFamily.Default, khmerLine = 1f)
    }
}

/** Shown until Typer is turned on and chosen: a yellow-edged card that opens Setup. */
@Composable
private fun NudgeCard(text: String, onClick: () -> Unit) {
    Box(
        Modifier.fillMaxWidth().clip(CardShape).background(TyperYellow.copy(alpha = 0.18f)).border(1.5.dp, TyperYellow, CardShape)
            .clickable(role = Role.Button, onClick = onClick).padding(16.dp),
    ) { Txt(text, 16, weight = FontWeight.SemiBold) }
}

/** Who made Typer, and where to find it, as on iOS. */
@Composable
private fun Credit(copy: Copy) {
    val context = LocalContext.current
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Txt(copy.madeBy, 13, color = muted)
        listOf("nelsokchhunly.vercel.app", "bayonlabs.pages.dev/typer").forEach { site ->
            Txt(site, 13, weight = FontWeight.SemiBold, color = TyperYellow, modifier = Modifier.clickable(role = Role.Button) {
                context.startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse("https://$site/")))
            })
        }
    }
}

/** The yellow header: icon tile, language switch, big name and tagline. Always ink on yellow, light or dark. */
@Composable
private fun Hero(copy: Copy, khmer: Boolean, onKhmerChange: (Boolean) -> Unit) {
    Box(Modifier.fillMaxWidth().background(TyperYellow), contentAlignment = Alignment.TopCenter) {
        Column(
            Modifier
                .widthIn(max = 640.dp)
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 48.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Box(
                    Modifier.size(64.dp).clip(RoundedCornerShape(16.dp)).background(TyperInk),
                    contentAlignment = Alignment.Center,
                ) { Txt("\u179F", 40, color = TyperCream, khmerLine = 1.3f) }
                Box(Modifier.weight(1f))
                LanguageSwitch(khmer, copy, onKhmerChange)
            }
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Txt("\u179F\u179A\u179F\u17C1\u179A", 52, weight = FontWeight.Bold, color = TyperInk, khmerLine = 1.4f)
                Txt("Typer", 22, weight = FontWeight.SemiBold, color = TyperInk.copy(alpha = 0.6f))
            }
            Txt(copy.tagline, 19, weight = FontWeight.Medium, color = TyperInk)
        }
    }
}

/** The page-coloured sheet with 28dp top corners that slides up 24dp over the yellow. */
@Composable
private fun Sheet(content: @Composable () -> Unit) {
    val lift = 24.dp
    Box(
        Modifier
            .fillMaxWidth()
            .layout { measurable, constraints ->
                val placeable = measurable.measure(constraints)
                val up = lift.roundToPx()
                layout(placeable.width, placeable.height - up) { placeable.place(0, -up) }
            }
            .clip(RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp))
            .background(MaterialTheme.colorScheme.background),
        contentAlignment = Alignment.TopCenter,
    ) {
        Column(
            Modifier
                .widthIn(max = 640.dp)
                .fillMaxWidth()
                .padding(start = 20.dp, end = 20.dp, top = 28.dp, bottom = 40.dp)
                .navigationBarsPadding(),
            verticalArrangement = Arrangement.spacedBy(28.dp),
        ) { content() }
    }
}

/** Re-reads the setup status on resume and when the window regains focus (the keyboard picker is a dialog, so it does not resume us). */
@Composable
private fun rememberSetupStatus(): SetupStatus {
    val context = LocalContext.current
    var refresh by remember { mutableIntStateOf(0) }
    LifecycleResumeEffect(Unit) {
        refresh++
        onPauseOrDispose { }
    }
    val focused = LocalWindowInfo.current.isWindowFocused
    LaunchedEffect(focused) { if (focused) refresh++ }
    return remember(refresh) { readSetupStatus(context) }
}

/** Khmer / EN capsule switch with an ink outline. Each option is a 48dp touch target around a 40dp pill. */
@Composable
internal fun LanguageSwitch(khmer: Boolean, copy: Copy, onChange: (Boolean) -> Unit, onYellow: Boolean = true) {
    // on the yellow hero it is ink; on the page, yellow on the page colour, so it shows in dark mode
    val line = if (onYellow) TyperInk else MaterialTheme.colorScheme.onSurfaceVariant
    val pill = if (onYellow) TyperInk else TyperYellow
    val pillText = if (onYellow) TyperYellow else TyperInk
    val text = if (onYellow) TyperInk else MaterialTheme.colorScheme.onSurface
    Row(Modifier.selectableGroup().border(1.5.dp, line, CircleShape)) {
        listOf(true to "\u1781\u17D2\u1798\u17C2\u179A", false to "EN").forEach { (isKhmer, label) ->
            val selected = khmer == isKhmer
            Box(
                Modifier
                    .sizeIn(minWidth = 56.dp, minHeight = 48.dp)
                    .clip(CircleShape)
                    .selectable(selected = selected, role = Role.RadioButton, onClick = { onChange(isKhmer) })
                    .semantics { contentDescription = if (isKhmer) copy.languageKhmer else copy.languageEnglish }
                    .padding(4.dp),
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    Modifier
                        .heightIn(min = 40.dp)
                        .sizeIn(minWidth = 48.dp)
                        .clip(CircleShape)
                        .background(if (selected) pill else Color.Transparent)
                        .padding(horizontal = 14.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Txt(label, 15, weight = FontWeight.SemiBold, color = if (selected) pillText else text, khmerLine = 1.3f)
                }
            }
        }
    }
}

@Composable
private fun SectionTitle(text: String) {
    Txt(
        text.uppercase(),
        13,
        weight = FontWeight.SemiBold,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        tracking = 1.2.sp,
    )
}

private val CardShape = RoundedCornerShape(16.dp)

@Composable
private fun Card(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Box(modifier.fillMaxWidth().clip(CardShape).background(MaterialTheme.colorScheme.surface)) { content() }
}

/** The yellow capsule with an ink outline and ink text, like iOS "Open Settings". */
@Composable
private fun PillButton(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) {
    Box(
        modifier
            .heightIn(min = 48.dp)
            .clip(CircleShape)
            .background(TyperYellow)
            .border(BorderStroke(1.5.dp, TyperInk), CircleShape)
            .semantics(mergeDescendants = true) {}
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 24.dp),
        contentAlignment = Alignment.Center,
    ) {
        Txt(text, 16, weight = FontWeight.Bold, color = TyperInk, khmerLine = 1.4f)
    }
}

@Composable
private fun StepCard(number: Int, step: Step, done: Boolean?, doneLabel: String, onClick: () -> Unit) {
    val colors = MaterialTheme.colorScheme
    Card {
        Row(Modifier.padding(14.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Box(
                Modifier
                    .size(34.dp)
                    .clip(CircleShape)
                    .background(TyperYellow)
                    .semantics { contentDescription = if (done == true) "$number, $doneLabel" else "$number" },
                contentAlignment = Alignment.Center,
            ) {
                if (done == true) {
                    Icon(painterResource(R.drawable.ic_done), null, Modifier.size(20.dp), tint = TyperInk)
                } else {
                    Txt(number.toString(), 17, weight = FontWeight.Bold, color = TyperInk, khmerLine = 1.3f)
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Txt(step.title, 17, weight = FontWeight.SemiBold)
                if (done == true) Txt(doneLabel, 14, weight = FontWeight.SemiBold)
                Txt(step.detail, 15, color = colors.onSurfaceVariant)
                step.button?.let { PillButton(it, onClick, Modifier.padding(top = 8.dp)) }
            }
        }
    }
}

/** "Theme", as on Gboard: Typer, Material You (Android 12+ only), Light or Dark. */
@Composable
private fun ThemeCard(copy: Copy) {
    val context = LocalContext.current
    var choice by remember { mutableStateOf(ThemeChoice.get(context)) }
    val offered = ThemeChoice.offered
    ChoiceCard(copy.themeTitle, copy.themeDetail, offered.map { copy.themeOptions[it.ordinal] }, offered.indexOf(choice)) { i ->
        choice = offered[i]
        ThemeChoice.set(context, choice)
    }
}

/** "Key vibration" as on iOS: the level named on the right, a slider that rests on its five steps and plays each one. */
@Composable
private fun VibrationCard(copy: Copy) {
    val context = LocalContext.current
    val vibrator = remember { HapticsChoice.vibrator(context) }
    var choice by remember { mutableStateOf(HapticsChoice.get(context)) }
    val colors = MaterialTheme.colorScheme
    Card {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Txt(copy.vibrationTitle, 17, weight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                Txt(copy.vibrationOptions[choice.ordinal], 15, color = colors.onSurfaceVariant)
            }
            Txt(copy.vibrationDetail, 15, color = colors.onSurfaceVariant)
            Slider(
                value = choice.ordinal.toFloat(),
                onValueChange = { v ->
                    val next = HapticsChoice.entries[v.roundToInt().coerceIn(0, HapticsChoice.entries.lastIndex)]
                    if (next != choice) {  // pick, and feel, each step as it is passed
                        choice = next
                        HapticsChoice.set(context, next)
                        next.play(vibrator)
                    }
                },
                valueRange = 0f..HapticsChoice.entries.lastIndex.toFloat(),
                steps = HapticsChoice.entries.size - 2,
                colors = SliderDefaults.colors(
                    thumbColor = TyperYellow,
                    activeTrackColor = TyperYellow,
                    inactiveTrackColor = colors.onSurfaceVariant.copy(alpha = 0.3f),
                    activeTickColor = TyperInk.copy(alpha = 0.5f),
                    inactiveTickColor = colors.onSurfaceVariant.copy(alpha = 0.6f),
                ),
                modifier = Modifier.semantics { contentDescription = copy.vibrationTitle },
            )
        }
    }
}

@Composable
private fun FontCard(copy: Copy) {
    val context = LocalContext.current
    val setFont = LocalSetFont.current
    var choice by remember { mutableStateOf(FontChoice.get(context)) }
    ChoiceCard(copy.fontTitle, copy.fontDetail, copy.fontOptions, FontChoice.entries.indexOf(choice)) { i ->
        choice = FontChoice.entries[i]
        setFont(choice)
    }
}

/** An on/off Keyboard setting from [KeyboardPrefs]. */
@Composable
private fun PrefSwitch(title: String, detail: String, get: (Context) -> Boolean, set: (Context, Boolean) -> Unit) {
    val context = LocalContext.current
    var on by remember { mutableStateOf(get(context)) }
    SwitchRow(title, detail, on) {
        on = it
        set(context, it)
    }
}

@Composable
private fun HeightCard(copy: Copy) {
    val context = LocalContext.current
    var choice by remember { mutableStateOf(KeyboardPrefs.height(context)) }
    ChoiceCard(copy.heightTitle, copy.heightDetail, copy.heightOptions, KeyboardPrefs.Height.entries.indexOf(choice)) { i ->
        choice = KeyboardPrefs.Height.entries[i]
        KeyboardPrefs.setHeight(context, choice)
    }
}

/** A setting that is on or off: title, detail and a compact iOS-style switch in Typer yellow; the whole row toggles it. */
@Composable
private fun SwitchRow(title: String, detail: String, on: Boolean, onChange: (Boolean) -> Unit) {
    val colors = MaterialTheme.colorScheme
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .toggleable(value = on, role = Role.Switch, onValueChange = onChange)
            .padding(horizontal = 14.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Txt(title, 16, weight = FontWeight.SemiBold)
            Txt(detail, 14, color = colors.onSurfaceVariant)
        }
        Switch(
            checked = on,
            onCheckedChange = null,
            thumbContent = {},  // keeps the thumb full size when off, as on iOS
            modifier = Modifier.scale(0.8f),
            colors = SwitchDefaults.colors(
                checkedTrackColor = TyperYellow,
                checkedThumbColor = Color.White,
                checkedBorderColor = Color.Transparent,
                uncheckedTrackColor = colors.onSurfaceVariant.copy(alpha = 0.3f),
                uncheckedThumbColor = Color.White,
                uncheckedBorderColor = Color.Transparent,
            ),
        )
    }
}

@Composable
private fun RowDivider() = HorizontalDivider(Modifier.padding(start = 14.dp), color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.2f))

/** A setting with a few options: title, detail, and a segmented row with the chosen option in Typer yellow. */
@Composable
private fun ChoiceCard(title: String, detail: String, options: List<String>, selected: Int, onSelect: (Int) -> Unit) {
    val colors = MaterialTheme.colorScheme
    Card {  // as iOS Settings: one row per option, a check on the picked one
        Column(Modifier.selectableGroup()) {
            Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Txt(title, 17, weight = FontWeight.SemiBold)
                Txt(detail, 15, color = colors.onSurfaceVariant)
            }
            options.forEachIndexed { i, option ->
                RowDivider()
                Row(
                    Modifier
                        .fillMaxWidth()
                        .heightIn(min = 48.dp)
                        .selectable(selected = i == selected, role = Role.RadioButton, onClick = { onSelect(i) })
                        .padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Txt(option, 16, modifier = Modifier.weight(1f))
                    if (i == selected) Box(Modifier.size(24.dp).clip(CircleShape).background(TyperYellow), contentAlignment = Alignment.Center) {
                        Icon(painterResource(R.drawable.ic_done), null, Modifier.size(16.dp), tint = TyperInk)
                    }
                }
            }
        }
    }
}

/** "Reset what Typer learned": asks first, then deletes the learned files; the Keyboard notices on its next keystroke. */
@Composable
private fun ResetLearningCard(copy: Copy) {
    val context = LocalContext.current
    var asking by remember { mutableStateOf(false) }
    var done by remember { mutableStateOf(false) }
    val colors = MaterialTheme.colorScheme
    Card {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Txt(copy.resetTitle, 17, weight = FontWeight.SemiBold)
            Txt(copy.resetDetail, 15, color = colors.onSurfaceVariant)
            if (done) Txt(copy.resetDone, 14, weight = FontWeight.SemiBold, modifier = Modifier.padding(top = 8.dp))
            else PillButton(copy.resetButton, { asking = true }, Modifier.padding(top = 8.dp))
        }
    }
    if (asking) {
        AlertDialog(
            onDismissRequest = { asking = false },
            text = { Txt(copy.resetConfirm, 17) },
            confirmButton = {
                TextButton(onClick = {
                    EngineData.resetLearning(context)
                    asking = false
                    done = true
                }) { Txt(copy.resetButton, 16, weight = FontWeight.Bold, color = colors.error) }
            },
            dismissButton = {
                TextButton(onClick = { asking = false }) { Txt(copy.resetCancel, 16, weight = FontWeight.SemiBold, color = colors.onSurface) }
            },
        )
    }
}

/** "Enjoying Typer?" once, after a few days of typing; Yes opens Play's review card. Either answer is final. */
@Composable
private fun RateDialog(copy: Copy) {
    val context = LocalContext.current
    var asking by remember { mutableStateOf(false) }
    LifecycleResumeEffect(Unit) {
        asking = KeyboardPrefs.shouldAskRating(context)
        onPauseOrDispose { }
    }
    if (!asking) return
    fun answer(yes: Boolean) {
        KeyboardPrefs.markRatingAsked(context)
        asking = false
        val activity = context as? android.app.Activity ?: return
        if (!yes) return
        val review = com.google.android.play.core.review.ReviewManagerFactory.create(activity)
        review.requestReviewFlow().addOnSuccessListener { review.launchReviewFlow(activity, it) }  // Play may show nothing; that's fine
    }
    val colors = MaterialTheme.colorScheme
    androidx.compose.ui.window.Dialog(onDismissRequest = { answer(false) }) {
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(28.dp)).background(colors.surface).padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Box(  // the app icon, as in the Hero
                Modifier.size(56.dp).clip(RoundedCornerShape(14.dp)).background(TyperInk),
                contentAlignment = Alignment.Center,
            ) { Txt("\u179F", 34, color = TyperCream, khmerLine = 1.3f) }
            Txt(copy.rateAsk, 20, weight = FontWeight.Bold, textAlign = TextAlign.Center, modifier = Modifier.padding(top = 8.dp))
            Txt(copy.rateDetail, 15, color = colors.onSurfaceVariant, textAlign = TextAlign.Center)
            PillButton(copy.rateYes, { answer(true) }, Modifier.fillMaxWidth().padding(top = 12.dp))
            TextButton(onClick = { answer(false) }, Modifier.fillMaxWidth()) { Txt(copy.rateNo, 16, weight = FontWeight.SemiBold, color = colors.onSurfaceVariant) }
        }
    }
}

@Composable
private fun TryIt(copy: Copy, khmer: Boolean) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        SectionTitle(copy.tryTitle)
        TryField(copy, khmer)
    }
}

/** The field to try the Keyboard in: home and the tour's last page. */
@Composable
internal fun TryField(copy: Copy, khmer: Boolean) {
    var text by rememberSaveable { mutableStateOf("") }
    var focused by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val bringIntoView = remember { BringIntoViewRequester() }
    val colors = MaterialTheme.colorScheme
    Column(Modifier.bringIntoViewRequester(bringIntoView)) {
        BasicTextField(
            value = text,
            onValueChange = { text = it },
            modifier = Modifier
                .fillMaxWidth()
                .testTag("try")
                // not an autofill field: focusing it then never waits on the system's autofill service (an ANR on a busy phone)
                .semantics { contentDataType = ContentDataType.None }
                .clip(CardShape)
                .background(colors.surface)
                .border(2.5.dp, if (focused) TyperYellow else Color.Transparent, CardShape)
                // Wait for the keyboard to take its space, then lift the field above it.
                .onFocusChanged {
                    focused = it.isFocused
                    if (it.isFocused) scope.launch { delay(350); bringIntoView.bringIntoView() }
                },
            textStyle = TextStyle(
                fontFamily = KantumruyPro,
                fontSize = 20.sp,
                lineHeight = if (khmer) 32.sp else 28.sp,
                color = colors.onSurface,
            ),
            cursorBrush = SolidColor(colors.onSurface),
            minLines = 2,
            maxLines = 5,
            decorationBox = { inner ->
                Box(Modifier.padding(16.dp)) {
                    if (text.isEmpty()) {
                        Txt(copy.tryHint, 20, color = colors.onSurfaceVariant, khmerLine = 1.6f)
                    }
                    inner()
                }
            },
        )
    }
}

/** Always ink with a yellow title and cream text, like iOS, in light and dark. */
@Composable
private fun PrivacyCard(copy: Copy) {
    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(TyperInk)) {
        Row(Modifier.padding(18.dp), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Icon(painterResource(R.drawable.ic_lock), null, Modifier.padding(top = 2.dp).size(22.dp), tint = TyperYellow)
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Txt(copy.aboutTitle, 17, weight = FontWeight.SemiBold, color = TyperYellow)
                Txt(copy.about, 15, color = TyperCream.copy(alpha = 0.85f))
            }
        }
    }
}
