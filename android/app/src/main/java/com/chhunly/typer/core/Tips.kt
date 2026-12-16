package com.chhunly.typer.core

/** One-time coach marks in the Keyboard, shown in this order, each until its action is done (ported from iOS Tips.swift). */
enum class Tip {
    PICK, LIST, LAYOUT, MODE;  // the main features only

    /** What the Keyboard shows right now; `idle` means plain letter keys: no panel, search or Clipboard open. */
    data class Context(val idle: Boolean, val composing: Boolean, val suggestions: Int, val sing: Boolean)

    fun text(khmer: Boolean): String = when (this) {
        PICK -> if (khmer) "ចុចពាក្យដែលបានណែនាំ ដើម្បីដាក់ជាខ្មែរ" else "Tap the suggestion to put it in Khmer"
        LIST -> if (khmer) "ចុចលេខ ដើម្បីមើលពាក្យផ្សេងទៀត" else "Tap the number to see more choices"
        LAYOUT -> if (khmer) "ចុច កខគ ដើម្បីវាយអក្សរខ្មែរផ្ទាល់" else "Tap កខគ to type Khmer letters directly"
        MODE -> if (khmer) "ចុច ខ ដើម្បីវាយអង់គ្លេស" else "Tap ខ to type English"
    }

    companion object {
        /** The first Tip not done, if it fits the moment; never a later one while an earlier waits, so they come one at a time. */
        fun current(done: Set<Tip>, c: Context): Tip? {
            if (!c.idle) return null
            val next = entries.firstOrNull { it !in done } ?: return null
            val fits = when (next) {
                PICK -> c.composing && c.suggestions > 0
                LIST -> c.composing && c.suggestions > 1
                LAYOUT, MODE -> !c.composing && c.sing  // the កខគ and ខ keys live on the Sing layout
            }
            return if (fits) next else null
        }
    }
}
