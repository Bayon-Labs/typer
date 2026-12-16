package com.chhunly.typer.core

/** "Enjoying Typer?", asked once in the Companion app after the Keyboard has been used on a few different days (as iOS RatePrompt.swift). */
object RatePrompt {
    const val MIN_DAYS = 5

    /** Ask only once, whatever the answer was, and only after [MIN_DAYS] days of typing. */
    fun shouldAsk(days: Int, asked: Boolean) = !asked && days >= MIN_DAYS

    /** The day count once the Keyboard opens on [today]: each day counts once, however often it opens. */
    fun countDay(lastDay: String?, today: String, days: Int) = if (lastDay == today) days else days + 1
}
