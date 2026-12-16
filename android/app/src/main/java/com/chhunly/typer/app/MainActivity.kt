package com.chhunly.typer.app

import com.chhunly.typer.ime.FontChoice
import androidx.compose.runtime.CompositionLocalProvider
import android.content.Context
import android.os.Bundle
import android.graphics.Color
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue

/** The Companion app: a tour on first open, then a short home screen with Features, Setup and Settings on sheets. */
/** Changes the font choice everywhere at once: saved for the Keyboard, applied to this screen now. */
val LocalSetFont = androidx.compose.runtime.staticCompositionLocalOf<(FontChoice) -> Unit> { {} }

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        setContent {
            var khmer by remember { mutableStateOf(prefs.getBoolean(KEY_KHMER, true)) }
            var font by remember { mutableStateOf(FontChoice.get(this)) }
            var onboarded by remember { mutableStateOf(prefs.getBoolean(KEY_ONBOARDED, false)) }
            // the home's yellow hero wants dark status bar icons in both modes; the tour sits on the page colour
            LaunchedEffect(onboarded) {
                if (onboarded) enableEdgeToEdge(statusBarStyle = SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT))
                else enableEdgeToEdge()
            }
            TyperTheme(khmer, systemFont = font == FontChoice.SYSTEM) {
                CompositionLocalProvider(LocalSetFont provides { choice: FontChoice -> font = choice; FontChoice.set(this, choice) }) {
                    val setKhmer = { on: Boolean -> khmer = on; prefs.edit().putBoolean(KEY_KHMER, on).apply() }
                    if (onboarded) CompanionScreen(khmer, setKhmer)
                    else OnboardingScreen(khmer, setKhmer) { onboarded = true; prefs.edit().putBoolean(KEY_ONBOARDED, true).apply() }
                }
            }
        }
    }

    private companion object {
        const val PREFS = "typer_app"
        const val KEY_KHMER = "khmer"
        const val KEY_ONBOARDED = "onboarded"
    }
}
