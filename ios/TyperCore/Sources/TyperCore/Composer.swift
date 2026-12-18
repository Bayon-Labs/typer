import Foundation

/// The keyboard's link to the host app. The real one wraps UITextDocumentProxy.
public protocol TextProxy: AnyObject {
    /// Text before the caret, as the host reports it (may or may not include marked text; may be nil).
    var documentContextBeforeInput: String? { get }
    /// UIKeyInput.hasText: true while the field holds anything, marked text included.
    var hasText: Bool { get }
    /// Replace the marked text (or insert at the caret) with `text`, marked, caret at its end. "" clears it.
    func setMarkedText(_ text: String)
    /// As `setMarkedText(_:)`, with the caret `caret` characters into `text` (editing inside the Phrase).
    func setMarkedText(_ text: String, caret: Int)
    /// Text after the caret, as the host reports it (nil: none, or not reported).
    var documentContextAfterInput: String? { get }
    /// The host's selected text (nil: none, or not reported).
    var selectedText: String? { get }
    /// Move the host's caret `offset` characters.
    func adjustTextPosition(byCharacterOffset offset: Int)
    /// Keep the marked text as plain text.
    func unmarkText()
    func insertText(_ text: String)
    func deleteBackward()
}

extension TextProxy {
    public func setMarkedText(_ text: String, caret: Int) { setMarkedText(text) }
    public var documentContextAfterInput: String? { nil }
    public var selectedText: String? { nil }
    public func adjustTextPosition(byCharacterOffset offset: Int) {}
}

/// Where engine work runs. The Rust engine is not thread-safe: every engine call goes through `async`/`sync`,
/// which must be one serial queue. `main` hops back to the main thread. Tests inject `.immediate`.
public struct Scheduler {
    public var async: (@escaping () -> Void) -> Void
    public var sync: (() -> Void) -> Void
    public var main: (@escaping () -> Void) -> Void

    public init(async: @escaping (@escaping () -> Void) -> Void, sync: @escaping (() -> Void) -> Void,
                main: @escaping (@escaping () -> Void) -> Void) {
        self.async = async
        self.sync = sync
        self.main = main
    }

    public static let immediate = Scheduler(async: { $0() }, sync: { $0() }, main: { $0() })

    public static func background() -> Scheduler {
        let q = DispatchQueue(label: "typer.engine", qos: .userInteractive)
        return Scheduler(async: { q.async(execute: $0) }, sync: { q.sync(execute: $0) },
                         main: { DispatchQueue.main.async(execute: $0) })
    }
}

/// How a field wants its keys. Everything but `.text` passes straight through, like English mode.
public enum FieldType { case text, email, number }

/// Sing Khmer typing rules from the macOS input method (macos/InputController.swift), adapted to touch.
/// Letters, `'`, spaces and ASCII punctuation build a Latin phrase shown as marked text, or as plain text
/// (`usesMarkedText: false`, the iOS Keyboard: ADR 0009); `suggestions` are its Khmer conversions. Every event
/// returns whether it consumed the key; if not, the keyboard does its normal thing with it.
public final class Composer {
    /// EN mode, the user's last choice: in the app group, so it sticks across apps and launches.
    private var english: Bool {
        get { defaults?.bool(forKey: "english") ?? false }
        set { defaults?.set(newValue, forKey: "english") }
    }
    private let defaults: UserDefaults?

    public private(set) var suggestions: [String] = []
    /// The phrase as typed, for the candidate bar's Latin chip.
    public private(set) var typed = ""
    /// Where in `typed` keys go: its end, unless the caret was moved inside the Phrase.
    /// iOS tells a keyboard nothing when the user taps or selects inside marked text (no textDidChange, the context
    /// leaves the marked text out wherever the caret is), so a Marked-text Phrase only gets it from the space-bar
    /// drag (`moveCaret`). A plain-text Phrase also follows the host's caret (`textChanged`).
    public private(set) var caret = 0
    /// Plain-text Phrase: the length of the host's selection inside the Phrase, starting at `caret`.
    public private(set) var selected = 0
    /// The space-bar drag is moving the caret: what the host reports meanwhile are its echoes, not the user's moves.
    public var dragging = false
    /// Seconds on a monotonic clock; tests may replace it.
    public var now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    public var isComposing: Bool { !typed.isEmpty }
    /// Emoji picked mid-phrase: they ride along after it (the engine only knows ASCII) and commit with it.
    private var tail = ""

    /// Sing layout: Latin keys, typed as Sing (Khmer mode) or as is (English mode). Khmer layout: Khmer letters,
    /// typed straight into the field.
    public enum Layout: String { case sing, khmer }
    /// The layout the user last picked; a field that forces Sing never overwrites it.
    public private(set) var chosen: Layout
    /// The layout in use: Sing in a secure, email or number field, else `chosen`.
    public var layout: Layout { layoutForced ? .sing : chosen }
    public var layoutForced: Bool { secure || field != .text }
    /// Whether the bar's rightmost slot switches layouts now; while a Phrase is open it keeps the Latin instead.
    public var canSwitchLayout: Bool { !isComposing && !layoutForced }

    /// "ខ" or "EN"; a secure, email or number field shows EN.
    public var mode: String { passthrough ? "EN" : "ខ" }

    /// Called on the main thread when new suggestions arrive after a key (they are computed off-thread).
    public var onSuggestions: (() -> Void)?

    /// Double space picks the top Suggestion (learned like a tap). Off: a second space does nothing.
    public var doubleSpacePick = true

    private let engine: Suggester
    private let scheduler: Scheduler
    private var suggestionsFor = ""  // the Phrase `suggestions` were computed for
    private var requestSeq = 0  // main thread: bumped on every Phrase change
    private let latest = LockedInt()  // same value, readable from the engine queue to skip stale work
    private let proxy: TextProxy
    private let usesMarkedText: Bool
    /// This Phrase is plain text in the field (decided when it starts): `usesMarkedText` is false and the host
    /// reports its context. Otherwise it is Marked text.
    private var plain = false
    private var secure = false
    private var field = FieldType.text
    private var anchor: String?  // marked text: the context before the caret when the phrase began
    private var shown = ""  // without marked text: the phrase as plain text in the document (ASCII)
    /// Plain-text Phrase: the host's text around the caret after each edit of a burst (a commit, a selection's delete,
    /// a space-bar drag), and when. The host may report those states late (Safari does after a burst); they are echoes,
    /// not the user's moves. Single keys don't count: the host doesn't echo them, and a tap back to where typing passed
    /// must not pass for one. A burst's in-between states mostly hold text that is gone from the field afterwards.
    private var produced: [(before: String, after: String, at: TimeInterval)] = []
    private var bursting = false

    /// `usesMarkedText: false`: the Phrase is plain text, so a tap or a selection in it is reported and followed
    /// (iOS hides both inside Marked text). A commit deletes the Phrase and inserts the choice. A host that reports
    /// no context gets Marked text for that Phrase, since the Composer could not see where its text is.
    public init(engine: Suggester, proxy: TextProxy, usesMarkedText: Bool = true,
                scheduler: Scheduler = .background(), layout: Layout = .sing,
                defaults: UserDefaults? = UserDefaults(suiteName: "group.com.bayonlabs.typer")) {
        chosen = layout
        self.defaults = defaults
        self.engine = engine
        self.scheduler = scheduler
        self.proxy = proxy
        self.usesMarkedText = usesMarkedText
    }

    private var passthrough: Bool {
        switch field {
        case .text: english || secure
        case .email, .number: true
        }
    }

    /// Passthrough is on (EN, or a secure/email/number field). If it came on mid-phrase
    /// (EN toggled in another keyboard instance), keep the phrase as typed.
    private func passingThrough() -> Bool {
        guard passthrough else { return false }
        _ = keepLatin()
        return true
    }

    /// A typed character: letter, `'`, space, punctuation, digit, emoji, ...
    public func key(_ text: String) -> Bool {
        if layout == .khmer {  // no Phrase, no Marked text, no engine
            proxy.insertText(text)
            return true
        }
        if passingThrough() { return false }
        if isComposing && hostCleared() { reset() }  // in case no textDidChange said so
        // Marked text only: a plain Phrase deletes one character per ASCII letter, so there emoji still commit.
        let emoji = !text.isEmpty && text.unicodeScalars.allSatisfy({ !$0.isASCII })
        // Inside the Phrase an emoji commits the top Suggestion with the emoji after it, like Android, in one write:
        // hosts may apply an insertText that follows a commit before the commit (the emoji landed before the word).
        if isComposing && !plain && caret < typed.count && emoji {
            commit(0, learn: false, then: text)
            return true
        }
        if isComposing && !plain && emoji {
            tail += text
            _ = write(typed + tail, final: false)
            return true
        }
        if text == " " && isComposing {
            let afterEmoji = !tail.isEmpty
            // double space: pick the top Suggestion, then a space; only at the Phrase's end, not while editing inside it
            if doubleSpacePick && (afterEmoji ? tail.hasSuffix(" ") : caret == typed.count && selected == 0 && typed.hasSuffix(" ")) {
                // the space goes in the commit's own write: hosts may apply a separate insertText before the commit
                commit(0, then: afterEmoji ? "" : " ")  // after an emoji the space is already in the tail
                return true
            }
            if afterEmoji {  // space after an emoji rides along; the Phrase stays open
                tail += " "
                _ = write(typed + tail, final: false)
                return true
            }
        }
        if !tail.isEmpty { commit(0, learn: false) }  // a key after the emoji starts afresh, like after a commit
        guard text.count == 1, let c = text.first else { return otherKey() }
        let starting = !isComposing
        // a letter, ' or digit starts a Phrase too (100 -> ១០០, មួយរយ); space and punctuation only join one, and punctuation
        // stays as typed in the suggestion: "knhom," -> ខ្ញុំ, and "mean 3 nak" -> មាន 3 នាក់
        guard c.isASCII && (c.isLetter || c == "'" || c.isNumber || isComposing && (c == " " || c.isPunctuation || c.isSymbol))
        else { return otherKey() }
        if plain && selected > 0 { deleteSelection() }  // the key replaces the selection, as the host would
        if starting {
            anchor = proxy.documentContextBeforeInput
            plain = !usesMarkedText && reportsContext()
        }
        // space separates words, never commits; never at the Phrase's start or next to another space
        let chars = Array(typed)
        if c != " " || caret > 0 && chars[caret - 1] != " " && (caret == chars.count || chars[caret] != " ") {
            insert(c)
            if plain {  // straight to the host's caret, which is the Phrase's caret
                send { proxy.insertText(String(c)) }
                shown = typed
            }
        }
        update()
        return true
    }

    /// The host reports text around the caret, or the field is empty. A field with text but no context at all is a
    /// host that reports none: there a plain Phrase couldn't be found again, so it gets Marked text.
    private func reportsContext() -> Bool {
        !(proxy.hasText && proxy.documentContextBeforeInput == nil && proxy.documentContextAfterInput == nil)
    }

    /// Plain Phrase: a proxy edit; during a burst, then a note of the host's text around the caret (see `produced`).
    private func send(_ edit: () -> Void) {
        edit()
        guard bursting else { return }
        produced.append((proxy.documentContextBeforeInput ?? "", proxy.documentContextAfterInput ?? "", now()))
        if produced.count > 64 { produced.removeFirst(produced.count - 64) }
    }

    /// Plain Phrase: the selected part of the Phrase goes, exactly that.
    private func deleteSelection() {
        bursting = true
        defer { bursting = false }
        clearSelection()
        let start = typed.index(typed.startIndex, offsetBy: caret)
        typed.removeSubrange(start..<typed.index(start, offsetBy: selected))
        selected = 0
        shown = typed
    }

    /// Plain Phrase: the field loses the selected text, exactly that. A delete of a selected word lets the host take a
    /// space next to it too (smart delete), which the Composer couldn't see, and a caret move to collapse it first may
    /// reach the host after the delete (Safari). So the selection is typed over with one of its letters, which is then
    /// deleted: two edits the host keeps in order, neither of them smart.
    private func clearSelection() {
        let start = typed.index(typed.startIndex, offsetBy: caret)
        let letter = typed[typed.index(start, offsetBy: selected - 1)]
        send { proxy.insertText(String(letter)) }
        send { proxy.deleteBackward() }
    }

    /// Emoji, non-ASCII, ...: insert the top suggestion, then let the key through.
    private func otherKey() -> Bool {
        if isComposing { commit(0, learn: false) }
        return false
    }

    /// `c` into the Phrase at the caret, the caret after it.
    private func insert(_ c: Character) {
        caret = min(caret, typed.count)
        typed.insert(c, at: typed.index(typed.startIndex, offsetBy: caret))
        caret += 1
    }

    public func backspace() -> Bool {
        if layout == .khmer { return khmerBackspace() }
        guard !passingThrough(), isComposing else { return false }
        if !tail.isEmpty {
            tail.removeLast()
            _ = write(typed + tail, final: false)  // the Phrase is unchanged: no new suggestions
            return true
        }
        if plain && selected > 0 {  // the selected part goes; all of it selected ends the Phrase, nothing committed
            deleteSelection()
            update()
            return true
        }
        guard caret > 0 else { return true }  // the caret is at the Phrase's start: nothing of it to delete
        typed.remove(at: typed.index(typed.startIndex, offsetBy: caret - 1))
        caret -= 1
        if plain {
            send { proxy.deleteBackward() }
            shown = typed
        }
        update()
        return true
    }

    /// Whether the open Phrase can hold a caret inside it: no emoji riding after it, and no selection.
    public var canMoveCaret: Bool { isComposing && tail.isEmpty && selected == 0 && !passthrough }

    /// The caret moved to `position` characters into the Phrase. The Phrase stays; keys and backspace work there.
    /// False when the Phrase can't hold a caret there (with emoji after it, only its end).
    public func caretMoved(_ position: Int) -> Bool {
        guard isComposing, !passthrough else { return false }
        if !tail.isEmpty { return position == (typed + tail).count }
        guard (0...typed.count).contains(position) else { return false }
        caret = position
        selected = 0
        return true
    }

    /// Space-bar drag mid-Phrase: move the caret `n` characters, kept inside the Phrase.
    public func moveCaret(by n: Int) -> Bool {
        guard canMoveCaret else { return false }
        let target = min(max(caret + n, 0), typed.count)
        if plain {
            bursting = true
            defer { bursting = false }
            if target != caret { send { proxy.adjustTextPosition(byCharacterOffset: target - caret) } }
            caret = target
            return true
        }
        guard caretMoved(target) else { return false }
        proxy.setMarkedText(typed, caret: caret)
        return true
    }

    /// Khmer layout: one backspace removes one Unicode scalar, even inside a stacked cluster. Hosts differ on
    /// what deleteBackward removes (cluster or scalar), so re-read the context and restore only what's missing.
    private func khmerBackspace() -> Bool {
        guard let ctx = proxy.documentContextBeforeInput, let cluster = ctx.last,
            cluster.unicodeScalars.count > 1  // one scalar (or no context): plain deleteBackward
        else { return false }
        let keep = String(String.UnicodeScalarView(cluster.unicodeScalars.dropLast()))
        let want = ctx.unicodeScalars.count - 1
        proxy.deleteBackward()
        let now = (proxy.documentContextBeforeInput ?? "").unicodeScalars.count
        if want > now { proxy.insertText(String(String.UnicodeScalarView(keep.unicodeScalars.suffix(want - now)))) }
        return true
    }

    public func returnKey() -> Bool { commitTop() }

    /// Commit the top Suggestion, learn nothing (only a tap or a double space is a Pick). False when there's nothing to commit.
    public func commitTop() -> Bool {
        guard !passingThrough(), isComposing else { return false }
        commit(0, learn: false)
        return true
    }

    public func candidateTapped(_ index: Int) -> Bool {
        guard !passingThrough(), isComposing else { return false }
        commit(index)
        return true
    }

    /// The Latin chip: insert the phrase exactly as typed, learn nothing.
    public func rawLatin() -> Bool {
        guard !passingThrough(), isComposing else { return false }
        _ = write(typed + tail, final: true)
        return true
    }

    /// Whether the ខ/EN key does anything right now; the keyboard dims it otherwise.
    public var canToggle: Bool { !isComposing && !secure && field == .text }

    /// Khmer <-> English. Ignored mid-phrase (a stray tap) and in fields that are English anyway.
    public func toggleMode() -> Bool {
        guard canToggle else { return false }
        english.toggle()
        return true
    }

    /// Sing <-> Khmer layout. Refused while a Phrase is open.
    public func switchLayout() -> Bool {
        guard canSwitchLayout else { return false }
        chosen = chosen == .sing ? .khmer : .sing
        return true
    }

    /// textDidChange / selectionDidChange, including the echoes of the Composer's own writes.
    /// Mid-phrase, if the caret no longer sits right after the phrase, keep the phrase as typed. A plain-text Phrase
    /// follows a caret or a selection inside it instead, and ends only when the caret leaves it.
    /// If the host cleared the field (a Send button), drop the phrase without writing anything.
    public func textChanged() -> Bool {
        guard isComposing else { return false }
        if plain && (dragging || echo()) { return false }
        if hostCleared() {
            reset()
            return true
        }
        if plain { return followHost() }
        guard !stillAfterPhrase() else { return false }
        return keepLatin()
    }

    /// The field is empty though the phrase is in it (marked or plain). A nil context alone proves nothing.
    private func hostCleared() -> Bool {
        !proxy.hasText && (proxy.documentContextBeforeInput ?? "").isEmpty && !(plain && echo())
    }

    /// Plain Phrase: the host reports a state the Composer's own edits went through in the last second, other than
    /// the latest one. A late echo of a burst of edits (Safari sends them after a commit), not a move of the user's.
    private func echo() -> Bool {
        if !(proxy.selectedText ?? "").isEmpty { return false }  // the Composer's edits never leave a selection
        let state = (proxy.documentContextBeforeInput ?? "", proxy.documentContextAfterInput ?? "")
        guard let last = produced.last, (last.before, last.after) != state else { return false }
        let t = now()
        return produced.dropLast().contains { $0.before == state.0 && $0.after == state.1 && t - $0.at < 1 }
    }

    /// Plain Phrase: find the host's caret, or its selection, in the Phrase. Not in it: the Phrase ends, its Latin
    /// already in the field as typed. A host that reports nothing at all leaves the Phrase as it is.
    private func followHost() -> Bool {
        let before = proxy.documentContextBeforeInput, after = proxy.documentContextAfterInput
        let sel = proxy.selectedText ?? ""
        if before == nil && after == nil && sel.isEmpty { return false }
        guard let (at, length) = locate(before: before ?? "", selected: sel, after: after ?? "") else {
            reset()
            return true
        }
        caret = at
        selected = length
        return false
    }

    /// Where the Phrase sits around the host's caret: the text before it ends with the Phrase up to the caret, the
    /// selection is the next part, and the text after it starts with the rest. The context the Phrase began after is
    /// left out on purpose: a late echo can stand in for it at the very start. Several fits: the current caret wins.
    private func locate(before: String, selected sel: String, after: String) -> (Int, Int)? {
        let chars = Array(typed)
        var fits: [Int] = []
        for at in 0...chars.count where at + sel.count <= chars.count {
            guard before.hasSuffix(String(chars[..<at])), String(chars[at..<at + sel.count]) == sel,
                  after.hasPrefix(String(chars[(at + sel.count)...])) else { continue }
            fits.append(at)
        }
        guard let at = fits.contains(caret) ? caret : fits.first else { return nil }
        return (at, sel.count)
    }

    /// Whether the text before the caret is what the Composer left there. A nil context counts as
    /// yes: some hosts never report it, and a false "moved" would end every phrase after one letter.
    private func stillAfterPhrase() -> Bool {
        guard let before = proxy.documentContextBeforeInput else { return true }
        if before.hasSuffix(typed + tail) || before == anchor { return true }  // iOS may or may not count marked text
        // the caret inside the Phrase, in a host that counts the marked text before it
        return caret < typed.count && before == (anchor ?? "") + typed.prefix(caret)
    }

    /// Focus left the field or the keyboard was dismissed: keep the phrase as typed.
    public func fieldEnded() -> Bool { keepLatin() }

    /// A new field, or its traits changed (iOS re-reports unchanged traits; those are ignored).
    public func fieldTraitsChanged(secure: Bool, type: FieldType) -> Bool {
        guard secure != self.secure || type != field else { return false }
        let kept = keepLatin()
        self.secure = secure
        field = type
        return kept
    }

    /// Marked text updates now; suggestions follow from the engine queue, the latest request wins.
    /// Until they land, the previous ones stay on the bar.
    private func update() {
        invalidate()
        if !typed.isEmpty {
            let input = typed, seq = requestSeq, latest = latest, engine = engine, scheduler = scheduler
            scheduler.async { [weak self] in
                guard latest.value == seq else { return }  // a newer key already superseded this one
                let result = engine.suggest(input, 9)
                scheduler.main {
                    guard let self, self.requestSeq == seq else { return }
                    self.suggestions = result
                    self.suggestionsFor = input
                    self.onSuggestions?()
                }
            }
        }
        _ = write(typed, final: typed.isEmpty)
    }

    private func invalidate() {
        requestSeq += 1
        latest.value = requestSeq
    }

    /// A Pick must come from the current Phrase: if its result hasn't landed, compute it now.
    /// `then`: typed text that goes in right after the commit, in the same write.
    private func commit(_ index: Int, learn: Bool = true, then: String = "") {
        let input = typed
        if suggestionsFor != input {
            scheduler.sync { suggestions = engine.suggest(input, 9) }
            suggestionsFor = input
        }
        guard suggestions.indices.contains(index) else {
            _ = write(input + tail + then, final: true)
            return
        }
        let choice = suggestions[index]
        let gap = !tail.isEmpty && input.hasSuffix(" ") && !choice.hasSuffix(" ") ? " " : ""  // "knhom 😀" -> "ខ្ញុំ 😀"
        if write(choice + gap + tail + then, final: true), learn {
            let engine = engine
            scheduler.async { engine.pick(input, index) }
        }
    }

    /// Leave the phrase in the document as it stands (Latin), no learning.
    private func keepLatin() -> Bool {
        guard isComposing else { return false }
        if !plain { proxy.unmarkText() }
        reset()
        return true
    }

    /// Plain Phrase, before it ends: the host's caret goes to the Phrase's end. A selection leaves the field first
    /// (`typed` keeps it: the write replaces the whole Phrase).
    private func caretToEnd() {
        if selected > 0 {
            clearSelection()
            let start = shown.index(shown.startIndex, offsetBy: caret)
            shown.removeSubrange(start..<shown.index(start, offsetBy: selected))
            selected = 0
        }
        if caret < shown.count { send { proxy.adjustTextPosition(byCharacterOffset: shown.count - caret) } }
        caret = shown.count
    }

    /// Show `text` as the phrase; `final` ends the phrase with `text` in the document.
    /// False if the fallback found the caret moved and kept the Latin instead.
    private func write(_ text: String, final: Bool) -> Bool {
        if !plain {
            if !final && text == typed && caret < typed.count { proxy.setMarkedText(text, caret: caret) } else { proxy.setMarkedText(text) }
        } else {
            bursting = final
            defer { bursting = false }
            if final { caretToEnd() }  // edits inside the Phrase went straight to the host: `shown` is the field's
            let same = zip(shown, text).prefix { $0 == $1 }.count
            let deletes = shown.count - same  // shown is ASCII: one deleteBackward per character
            if deletes > 0 && proxy.documentContextBeforeInput?.hasSuffix(shown) != true {
                _ = keepLatin()  // don't delete blind: that could eat the user's text
                return false
            }
            for _ in 0..<deletes { send { proxy.deleteBackward() } }
            let rest = text.dropFirst(same)
            if !rest.isEmpty { send { proxy.insertText(String(rest)) } }
            shown = text
        }
        if final {
            if !plain { proxy.unmarkText() }
            reset()
        }
        return true
    }

    private func reset() {
        typed = ""
        caret = 0
        selected = 0
        plain = false
        tail = ""
        shown = ""
        anchor = nil
        suggestions = []
        suggestionsFor = ""
        invalidate()
    }
}

private final class LockedInt {
    private let lock = NSLock()
    private var v = 0
    var value: Int {
        get { lock.lock(); defer { lock.unlock() }; return v }
        set { lock.lock(); v = newValue; lock.unlock() }
    }
}
