package com.chhunly.typer.core

import java.util.concurrent.Callable
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/** The Keyboard's link to the host app. The real one wraps InputConnection (ime/ProxyAdapter.kt). */
interface TextProxy {
    /** Text before the caret, as the host reports it (may or may not include marked text; may be null). */
    val documentContextBeforeInput: String?

    /** Replace the marked text (or insert at the caret) with `text`, marked, caret at its end. "" clears it. */
    fun setMarkedText(text: String)

    /** As [setMarkedText], with the caret `caret` characters into `text` (Android: editing inside the Phrase). */
    fun setMarkedText(text: String, caret: Int) = setMarkedText(text)

    /** Keep the marked text as plain text. */
    fun unmarkText()
    fun insertText(text: String)
    fun deleteBackward()

    /**
     * Whether the caret still sits right after the marked text, when the host can tell exactly (Android reports the
     * composing span in onUpdateSelection). Null: unknown, so the Composer judges from the context, as on iOS.
     */
    fun caretAfterMarkedText(typed: String): Boolean? = null
}

/**
 * Where engine work runs. The Rust engine is not thread-safe: every engine call goes through [async] / [sync],
 * which must be one serial thread. [main] hops back to the main thread. Tests use [immediate].
 */
class Scheduler(
    val async: (() -> Unit) -> Unit,
    val sync: (() -> Unit) -> Unit,
    val main: (() -> Unit) -> Unit,
) {
    companion object {
        val immediate = Scheduler({ it() }, { it() }, { it() })

        /** One engine thread; `main` posts to the UI thread (the Keyboard passes Handler::post). */
        fun background(main: (Runnable) -> Unit): Scheduler {
            val q: ExecutorService = Executors.newSingleThreadExecutor { r ->
                Thread(r, "typer-engine").also { it.priority = Thread.MAX_PRIORITY - 1 }
            }
            return Scheduler(
                async = { job -> q.execute(job) },
                sync = { job ->
                    if (Thread.currentThread().name == "typer-engine") job() else q.submit(Callable { job() }).get()
                },
                main = { job -> main(Runnable(job)) },
            )
        }
    }
}

/** How a field wants its keys. Everything but TEXT passes straight through, like English mode. */
enum class FieldType { TEXT, EMAIL, URL, NUMBER }

/**
 * Sing Khmer typing rules, ported from ios/TyperCore Composer.swift (itself from the macOS input method) and kept
 * in step with it by fixtures/composer.json. Letters, `'`, spaces and ASCII punctuation build a Latin Phrase
 * shown as Marked text; [suggestions] are its Khmer conversions. Every event returns whether it consumed the key;
 * if not, the Keyboard does its normal thing with it.
 */
class Composer(
    private val engine: Suggester,
    private val proxy: TextProxy,
    /** `false` is the fallback for hosts that mishandle marked text: the Phrase is typed as plain text, and a
     *  commit deletes its length and inserts the choice. */
    private val usesMarkedText: Boolean,
    private val scheduler: Scheduler,
) {
    companion object {
        /** Shared by every Keyboard instance while the process lives, like macOS and iOS. */
        @Volatile private var english = false
    }

    var suggestions: List<String> = emptyList()
        private set

    /** The Phrase as typed, for the strip's abc control. */
    var typed = ""
        private set
    val isComposing get() = typed.isNotEmpty()

    /** Emoji (and spaces after them) typed mid-Phrase, one entry per key: they ride along after it and commit with it. */
    private val tail = mutableListOf<String>()

    /** What the marked text shows: the Phrase, then its emoji tail. */
    val marked get() = typed + tail.joinToString("")

    /** Where in [typed] keys go: its end, unless the caret was moved inside the Phrase (marked text only). */
    var caret = 0
        private set

    /** "ខ" or "EN"; a secure, email or number field shows EN, and a URL field starts EN. */
    val mode: String get() = if (passthrough) "EN" else "ខ"

    /** Called on the main thread when new Suggestions arrive after a key (they are computed off-thread). */
    var onSuggestions: (() -> Unit)? = null

    /** Double space picks the top Suggestion (learned like a tap). Off: a second space does nothing. */
    var doubleSpacePick = true

    private var suggestionsFor = ""  // the Phrase `suggestions` were computed for
    private var requestSeq = 0  // main thread: bumped on every Phrase change
    private val latest = AtomicInteger()  // same value, readable from the engine thread to skip stale work
    private var secure = false
    private var fieldType = FieldType.TEXT
    private var urlKhmer = false  // ខ tapped in this URL field (a search in Khmer); the global mode stays as it was
    private var anchor: String? = null  // marked text: the context before the caret when the Phrase began
    private var shown = ""  // without marked text: the Phrase as plain text in the document (ASCII)

    private val passthrough: Boolean
        get() = when (fieldType) {
            FieldType.TEXT -> english || secure
            FieldType.URL -> !urlKhmer || secure
            FieldType.EMAIL, FieldType.NUMBER -> true
        }

    /** Passthrough is on. If it came on mid-Phrase (EN toggled in another instance), keep the Phrase as typed. */
    private fun passingThrough(): Boolean {
        if (!passthrough) return false
        keepLatin()
        return true
    }

    /** A typed character: letter, `'`, space, punctuation, digit, emoji, ... */
    fun key(text: String): Boolean {
        if (passingThrough()) return false
        // Marked text only: the fallback deletes one character per ASCII letter, so there emoji still commit.
        if (isComposing && usesMarkedText && caret == typed.length && text.isNotEmpty() &&
            text.none { it.code < 128 || it in '\u1780'..'\u17FF' }) {
            tail += text
            write(marked, final = false)
            return true
        }
        if (text == " " && tail.isNotEmpty()) {
            if (doubleSpacePick && tail.last() == " ") commit(0)  // double space: pick the top Suggestion (the space is in the tail)
            else { tail += " "; write(marked, final = false) }  // space after an emoji rides along; the Phrase stays open
            return true
        }
        if (tail.isNotEmpty()) commit(0, learn = false)  // a key after the emoji starts afresh, like after a commit
        if (text.codePointCount(0, text.length) != 1) return otherKey()
        val c = text[0]
        val starting = !isComposing
        val ascii = c.code < 128
        when {
            ascii && (c.isLetter() || c == '\'' || c in '0'..'9') -> insert(c)  // a digit starts a Phrase too: 100 -> ១០០, មួយរយ
            c == ' ' && isComposing -> {  // space separates words; a second one inserts the top Suggestion, then a space
                if (doubleSpacePick && caret == typed.length && typed.endsWith(' ')) {  // only at the Phrase's end, not while editing inside it
                    commit(0)
                    proxy.insertText(" ")
                    return true
                }
                if (caret > 0 && typed[caret - 1] != ' ' && typed.getOrNull(caret) != ' ') insert(c)
            }
            isComposing && ascii && (c in ASCII_PUNCTUATION || c in '0'..'9') -> insert(c)  // stays as typed: "knhom," -> ខ្ញុំ, and "mean 3 nak" -> មាន 3 នាក់
            else -> return otherKey()
        }
        if (starting) anchor = proxy.documentContextBeforeInput
        update()
        return true
    }

    /** Emoji, non-ASCII, ...: insert the top Suggestion, then let the key through. */
    private fun otherKey(): Boolean {
        if (isComposing) commit(0, learn = false)
        return false
    }

    private fun insert(c: Char) {
        if (!isComposing) caret = 0
        typed = typed.substring(0, caret) + c + typed.substring(caret)
        caret++
    }

    fun backspace(): Boolean {
        if (passingThrough() || !isComposing) return false
        if (tail.isNotEmpty()) {
            tail.removeAt(tail.lastIndex)
            write(marked, final = false)  // the Phrase is unchanged: no new suggestions
            return true
        }
        if (caret == 0) return true  // the caret is at the Phrase's start: nothing of it to delete
        typed = typed.removeRange(caret - 1, caret)
        caret--
        update()
        return true
    }

    /**
     * The caret moved to `position` characters into the Phrase (a tap or a space-bar drag inside the marked text).
     * The Phrase stays, keys and backspace work there. False when the Phrase can't hold a caret (no marked text).
     */
    fun caretMoved(position: Int): Boolean {
        if (!isComposing || !usesMarkedText || passthrough) return false
        if (tail.isNotEmpty()) return position == marked.length  // with emoji after it, the caret stays at the end
        if (position !in 0..typed.length) return false
        caret = position
        return true
    }

    /** Space-bar drag mid-Phrase: move the caret `by` characters, kept inside the Phrase. */
    fun moveCaret(by: Int): Boolean {
        if (!caretMoved((caret + by).coerceIn(0, typed.length))) return false
        proxy.setMarkedText(typed, caret)
        return true
    }

    fun returnKey(): Boolean = commitTop()

    /** Commit the top Suggestion, learn nothing (only a tap or a double space is a Pick). False when there's nothing to commit. */
    fun commitTop(): Boolean {
        if (passingThrough() || !isComposing) return false
        commit(0, learn = false)
        return true
    }

    fun candidateTapped(index: Int): Boolean {
        if (passingThrough() || !isComposing) return false
        commit(index)
        return true
    }

    /** The abc control: insert the Phrase exactly as typed, learn nothing. */
    fun rawLatin(): Boolean {
        if (passingThrough() || !isComposing) return false
        write(marked, final = true)
        return true
    }

    /** Whether the ខ/EN key does anything right now; the Keyboard dims it otherwise. */
    val canToggle: Boolean get() = !isComposing && !secure && (fieldType == FieldType.TEXT || fieldType == FieldType.URL)

    /**
     * Khmer <-> English. Ignored mid-Phrase (a stray tap) and in fields that are English anyway. In a URL field it
     * switches only that field, so typing a search in Khmer leaves the global mode alone.
     */
    fun toggleMode(): Boolean {
        if (!canToggle) return false
        if (fieldType == FieldType.URL) urlKhmer = !urlKhmer else english = !english
        return true
    }

    /**
     * The selection or text changed (onUpdateSelection), including the echoes of the Composer's own writes.
     * Mid-Phrase, if the caret no longer sits right after the Phrase, keep the Phrase as typed.
     */
    fun textChanged(khmer: Boolean = false): Boolean {
        if (!isComposing || stillAfterPhrase()) return false
        return if (khmer) leaveKhmer() != null else keepLatin()
    }

    /** What [leaveKhmer] put in for which Phrase, so the Keyboard can offer to take it back. */
    data class Left(val latin: String, val khmer: String)

    /**
     * Android: the caret left the Phrase, so the Phrase goes in as its top Suggestion, as return does (computed now if
     * it's stale), and nothing is learned. Null when there was no Phrase.
     */
    fun leaveKhmer(): Left? {
        if (passingThrough() || !isComposing) return null
        val latin = marked
        val written = commit(0, learn = false) ?: return null
        return Left(latin, written).also { lastLeft = it }
    }

    /** The latest [leaveKhmer]. */
    var lastLeft: Left? = null
        private set

    /** Take a [leaveKhmer] back: `latin` is the Phrase again, caret at its end, over the editor's composing region. */
    fun resume(latin: String): Boolean {
        if (passthrough || isComposing || latin.isEmpty() || !usesMarkedText || latin.any { it.code >= 128 }) return false
        typed = latin
        caret = latin.length
        anchor = null
        update()
        return true
    }

    /**
     * Whether the text before the caret is what the Composer left there. A null context counts as yes: some hosts
     * never report it, and a false "moved" would end every Phrase after one letter.
     */
    private fun stillAfterPhrase(): Boolean {
        if (usesMarkedText) proxy.caretAfterMarkedText(marked)?.let { return it }
        val before = proxy.documentContextBeforeInput ?: return true
        if (!usesMarkedText) return before.endsWith(shown)
        return before.endsWith(marked) || before == anchor  // the host may or may not count marked text
    }

    /** Focus left the field or the Keyboard was hidden: keep the Phrase as typed. */
    fun fieldEnded(): Boolean = keepLatin()

    /** A new field, or its traits changed (re-reported unchanged traits are ignored). */
    fun fieldTraitsChanged(secure: Boolean, type: FieldType): Boolean {
        if (secure == this.secure && type == fieldType) return false
        val kept = keepLatin()
        this.secure = secure
        fieldType = type
        urlKhmer = false
        return kept
    }

    /** Marked text updates now; Suggestions follow from the engine thread, the latest request wins. */
    private fun update() {
        invalidate()
        if (typed.isNotEmpty()) {
            val input = typed
            val seq = requestSeq
            scheduler.async {
                if (latest.get() != seq) return@async  // a newer key already superseded this one
                val result = engine.suggest(input, 9)
                scheduler.main {
                    if (requestSeq != seq) return@main
                    suggestions = result
                    suggestionsFor = input
                    onSuggestions?.invoke()
                }
            }
        }
        write(typed, final = typed.isEmpty())
    }

    private fun invalidate() {
        requestSeq++
        latest.set(requestSeq)
    }

    /** A Pick must come from the current Phrase: if its result hasn't landed, compute it now. */
    /** Returns what went in, or null if the fallback found the caret moved and kept the Latin. */
    private fun commit(index: Int, learn: Boolean = true): String? {
        val input = typed
        if (suggestionsFor != input) {
            scheduler.sync { suggestions = engine.suggest(input, 9) }
            suggestionsFor = input
        }
        if (index !in suggestions.indices) return (input + tail.joinToString("")).takeIf { write(it, final = true) }
        val written = withTail(suggestions[index])
        if (!write(written, final = true)) return null
        if (learn) scheduler.async { engine.pick(input, index) }
        return written
    }

    /** What a Suggestion writes: itself, then the emoji tail ("knhom 😀" -> "ខ្ញុំ 😀"). The strip shows this too. */
    fun withTail(choice: String): String {
        if (tail.isEmpty()) return choice
        val gap = if (typed.endsWith(' ') && !choice.endsWith(' ')) " " else ""
        return choice + gap + tail.joinToString("")
    }

    /** Leave the Phrase in the document as it stands (Latin), no learning. */
    private fun keepLatin(): Boolean {
        if (!isComposing) return false
        if (usesMarkedText) proxy.unmarkText()
        reset()
        return true
    }

    /**
     * Show `text` as the Phrase; `final` ends the Phrase with `text` in the document. False if the fallback found
     * the caret moved and kept the Latin instead.
     */
    private fun write(text: String, final: Boolean): Boolean {
        if (usesMarkedText) {
            if (!final && text == typed && caret < typed.length) proxy.setMarkedText(text, caret) else proxy.setMarkedText(text)
        } else {
            val same = shown.zip(text).takeWhile { it.first == it.second }.size
            val deletes = shown.length - same  // shown is ASCII: one deleteBackward per character
            if (deletes > 0 && proxy.documentContextBeforeInput?.endsWith(shown) != true) {
                keepLatin()  // don't delete blind: that could eat the user's text
                return false
            }
            repeat(deletes) { proxy.deleteBackward() }
            val rest = text.substring(same)
            if (rest.isNotEmpty()) proxy.insertText(rest)
            shown = text
        }
        if (final) {
            if (usesMarkedText) proxy.unmarkText()
            reset()
        }
        return true
    }

    private fun reset() {
        typed = ""
        tail.clear()
        caret = 0
        shown = ""
        anchor = null
        suggestions = emptyList()
        suggestionsFor = ""
        invalidate()
    }
}

/** Swift's Character.isPunctuation || isSymbol over ASCII: every printable character but letters, digits, space. */
private const val ASCII_PUNCTUATION = "!\"#\$%&'()*+,-./:;<=>?@[\\]^_`{|}~"
