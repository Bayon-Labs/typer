package com.chhunly.typer.ime

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

/**
 * Key vibration, five steps as on iOS: off, light, medium, firm, strong (medium by default). The Companion app sets it
 * with a slider that plays each step; the Keyboard reads it each time it opens. The old "System" choice reads as medium.
 */
enum class HapticsChoice {
    OFF, LIGHT, MEDIUM, FIRM, STRONG;

    /**
     * One key tap at this strength. Most phones ship four tuned taps (texture tick, tick, click, heavy click): those
     * first, as the maker made them to be felt. Otherwise a pulse that gets stronger (amplitude control) or longer
     * (full strength only; under ~10 ms a motor barely spins up, a Vivo felt nothing). Tune the tables if a step is off.
     */
    fun play(vibrator: Vibrator?) {
        if (this == OFF || vibrator == null || Build.VERSION.SDK_INT < 26) return
        val i = ordinal - 1
        val effect = when {
            Build.VERSION.SDK_INT >= 30 && vibrator.areAllEffectsSupported(*PRESET) == Vibrator.VIBRATION_EFFECT_SUPPORT_YES ->
                runCatching { VibrationEffect.createPredefined(PRESET[i]) }.getOrElse { VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK) }
            vibrator.hasAmplitudeControl() -> VibrationEffect.createOneShot(15, AMPLITUDE[i])
            else -> VibrationEffect.createOneShot(MILLIS[i], VibrationEffect.DEFAULT_AMPLITUDE)
        }
        vibrator.vibrate(effect, ATTRS)  // see ATTRS
    }

    companion object {
        private const val PREFS = "typer_keyboard"
        private const val KEY = "haptics"
        private val PRESET = intArrayOf(
            TEXTURE_TICK, VibrationEffect.EFFECT_TICK, VibrationEffect.EFFECT_CLICK, VibrationEffect.EFFECT_HEAVY_CLICK,
        )
        /** VibrationEffect.EFFECT_TEXTURE_TICK, the lightest preset: hidden in the SDK, though phones list it as supported. */
        private const val TEXTURE_TICK = 21
        /**
         * Untagged (or tagged media, on Android 12), a short buzz is filed as touch feedback, and a phone with its touch
         * vibration off drops it (a Vivo: "finished", never felt). Typer has its own Off, so it goes out as a notification
         * buzz. ponytail: muted too if notification vibration is off; VibrationAttributes USAGE_MEDIA on 33+ if that bites.
         */
        private val ATTRS = android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_NOTIFICATION).build()
        private val AMPLITUDE = intArrayOf(50, 100, 170, 255)
        private val MILLIS = longArrayOf(10, 15, 22, 30)

        fun get(context: Context): HapticsChoice {
            val name = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            return entries.firstOrNull { it.name == name } ?: MEDIUM
        }

        fun set(context: Context, choice: HapticsChoice) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, choice.name).apply()
        }

        fun vibrator(context: Context): Vibrator? =
            if (Build.VERSION.SDK_INT >= 31) context.getSystemService(VibratorManager::class.java)?.defaultVibrator
            else @Suppress("DEPRECATION") context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
    }
}
