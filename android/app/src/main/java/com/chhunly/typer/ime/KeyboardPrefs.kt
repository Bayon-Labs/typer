package com.chhunly.typer.ime

import android.content.Context
import com.chhunly.typer.core.RatePrompt
import java.util.Calendar

/**
 * The Keyboard's simple switches, set in the Companion app and read by the Keyboard each time it opens:
 * auto-capitalisation and double-space for a period (English mode), double space to pick (Khmer), key sound, a number row above the letters, and
 * the keyboard's height.
 */
object KeyboardPrefs {
    private const val PREFS = "typer_keyboard"

    enum class Height(val scale: Float) { SHORT(0.88f), NORMAL(1f), TALL(1.12f) }

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun flag(c: Context, key: String, default: Boolean) = prefs(c).getBoolean(key, default)
    private fun set(c: Context, key: String, on: Boolean) = prefs(c).edit().putBoolean(key, on).apply()

    fun autoCap(c: Context) = flag(c, "auto_cap", true)
    fun setAutoCap(c: Context, on: Boolean) = set(c, "auto_cap", on)
    fun doubleSpace(c: Context) = flag(c, "double_space", true)
    fun setDoubleSpace(c: Context, on: Boolean) = set(c, "double_space", on)
    fun keySound(c: Context) = flag(c, "key_sound", false)
    fun setKeySound(c: Context, on: Boolean) = set(c, "key_sound", on)
    fun doubleSpacePick(c: Context) = flag(c, "double_space_pick", true)
    fun setDoubleSpacePick(c: Context, on: Boolean) = set(c, "double_space_pick", on)
    fun numberRow(c: Context) = flag(c, "number_row", false)
    fun setNumberRow(c: Context, on: Boolean) = set(c, "number_row", on)

    fun height(c: Context): Height = prefs(c).getString("height", null)?.let { n -> Height.entries.firstOrNull { it.name == n } } ?: Height.NORMAL
    fun setHeight(c: Context, h: Height) = prefs(c).edit().putString("height", h.name).apply()

    /** Counts today towards the rating question; the Keyboard calls it each time it opens. */
    fun noteUse(c: Context) {
        val p = prefs(c)
        val today = Calendar.getInstance().let { "${it.get(Calendar.YEAR)}-${it.get(Calendar.DAY_OF_YEAR)}" }
        val last = p.getString("rate_last_day", null)
        if (last != today) p.edit().putString("rate_last_day", today).putInt("rate_days", RatePrompt.countDay(last, today, p.getInt("rate_days", 0))).apply()
    }
    fun shouldAskRating(c: Context) = RatePrompt.shouldAsk(prefs(c).getInt("rate_days", 0), prefs(c).getBoolean("rate_asked", false))
    fun markRatingAsked(c: Context) = prefs(c).edit().putBoolean("rate_asked", true).apply()
}
