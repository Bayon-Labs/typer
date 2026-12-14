import SwiftUI
import UIKit
import os

/// UITextDocumentProxy as TyperCore's TextProxy. The system proxy is read live, so a re-set controller is fine.
final class ProxyAdapter: TextProxy {
    private let proxy: () -> UITextDocumentProxy
    init(_ proxy: @escaping () -> UITextDocumentProxy) { self.proxy = proxy }
    var documentContextBeforeInput: String? { proxy().documentContextBeforeInput }
    var hasText: Bool { proxy().hasText }
    func setMarkedText(_ text: String) {
        proxy().setMarkedText(text, selectedRange: NSRange(location: (text as NSString).length, length: 0))
    }
    func unmarkText() { proxy().unmarkText() }
    func insertText(_ text: String) { proxy().insertText(text) }
    func deleteBackward() { proxy().deleteBackward() }
}

/// Composer state the SwiftUI view shows; bumped after every event.
final class KeyboardModel: ObservableObject {
    @Published var typed = ""
    @Published var trackpad = false  // holding space: the keys go blank and the finger moves the caret
    @Published var suggestions: [String] = []
    /// English mode: the word before the caret, then up to two iOS completions or fixes for it; empty hides them.
    @Published var englishWords: [String] = []
    /// What space or punctuation will turn the word into (Auto-Correction); the bar highlights it.
    @Published var correction: String?
    /// The all-Suggestions panel is open in place of the keys.
    @Published var showAll = false
    /// The Emoji panel is open in place of the keys; `emojiSections` is what it shows, fixed while open.
    @Published var showEmoji = false
    var emojiSections: [EmojiSection] = []
    var emojiTones: (String) -> [String] = { _ in [] }
    var emojiDisplay: (String) -> String = { $0 }
    var emojiSearch: (String) -> [String] = { _ in [] }
    /// Search mode: the Sing letter keys under a field and a results row. Keys edit `emojiQuery`, never the Host app.
    @Published var emojiSearching = false
    @Published var emojiQuery = ""
    /// Recents (as of opening) for an empty query, else the matches.
    var emojiResults: [String] {
        emojiQuery.trimmingCharacters(in: .whitespaces).isEmpty
            ? emojiSections.first { $0.title == "Recently Used" }?.emoji ?? [] : Array(emojiSearch(emojiQuery).prefix(50))
    }
    /// The Clipboard panel is open in place of the keys; `clips` is what it shows, fixed while open.
    @Published var showClipboard = false
    @Published var clips: [Clip] = []
    /// The Clipboard button may show: Full Access and not a password field (the bar still hides it while composing).
    var clipboardAllowed = false
    /// The Fresh clip's text while the strip offers it.
    @Published var fresh: String?
    /// A copy was noticed under a minute ago but not read yet: the strip offers "Paste" without its text.
    @Published var freshPending = false
    @Published var needsGlobe = false
    @Published var shift = Shift.off
    @Published var page = Page.letters
    @Published var mode = "ខ"  // the Composer's mode label
    @Published var layout = Composer.Layout.sing
    @Published var layoutForced = false  // password, email, number: Sing only
    @Published var canToggle = true
    @Published var returnLabel = "return"
    /// The coach mark showing now (see Tip); done ones never come back. The App's language setting is not readable here: Khmer.
    @Published var tip: Tip? { didSet { if (tip == nil) != (oldValue == nil) { tipShownChanged?() } } }
    var tipShownChanged: (() -> Void)?
    /// A showing tip gets its own strip on top: the keyboard grows by it, so the bubble never covers a key.
    static let tipStrip: CGFloat = 44
    var tipInset: CGFloat { tip == nil ? 0 : Self.tipStrip }
    private var tipsDone = Tip.loadDone()
    // the app's language, readable only with Full Access; Khmer otherwise
    let tipKhmer = UserDefaults(suiteName: "group.com.bayonlabs.typer")?.object(forKey: "khmer") as? Bool ?? true
    func tipDone(_ t: Tip) {
        guard tipsDone.insert(t).inserted else { return }
        t.markDone()
        if tip == t { tip = nil }
    }
    func updateTip(_ c: Tip.Context) {
        let next = Tip.current(done: tipsDone, c)
        if next != tip { tip = next }
    }
    @Published var returnProminent = false
    var autoCap = AutoCap.Kind.sentences
    /// The app's Caps Lock setting: a quick second shift tap locks.
    var capsLock = true
    /// The user set shift by hand since the last key; auto-cap leaves it alone until a key is typed.
    var shiftChosen = false
    private var lastShiftTap = Date.distantPast
    private var slotShown = "កខគ", slotSince = Date.distantPast

    /// Keys currently held down, for the highlight and pop-up preview.
    @Published var pressed: [Key] = []
    /// The open long-press panel and its highlighted option.
    @Published var panel: LongPressPanel?
    @Published var panelSelected = 0

    enum Shift { case off, once, lock }
    typealias Page = KeyPage

    /// The one layout both the drawn keys and the touch layer use; empty while the all-Suggestions panel replaces the keys.
    /// `height`: the view's real height, which iOS may leave short of `self.height` (see KeyLayout.fit).
    func keys(width: CGFloat, height: CGFloat = .infinity) -> [Key] { KeyLayout.fit(unfitted(width: width), height: height) }

    private func unfitted(width: CGFloat) -> [Key] {
        if emojiSearching { return searchKeys(width: width) }
        if showEmoji || showAll && !typed.isEmpty { return [] }
        let bar = !typed.isEmpty || !englishWords.isEmpty ? []
            : layout == .khmer ? KeyLayout.khmerPunctuation : mode == "EN" ? KeyLayout.englishPunctuation : KeyLayout.punctuation
        let all = KeyLayout.keys(width: width, page: page, upper: shift != .off, globe: needsGlobe, bar: bar,
                                 khmer: layout == .khmer, clipboard: clipboardAllowed, fresh: fresh != nil || freshPending)
        return showClipboard ? all.filter { $0.rect.minY < KeyLayout.rowsTop } : all  // the panel replaces the keys, the strip stays
    }

    /// English letters, lowercase, below the field and results row; the rows shrink so it all fits the panel's own height.
    /// No emoji or ខ/EN key, so space grows over their place.
    private func searchKeys(width: CGFloat) -> [Key] {
        let keys = KeyLayout.keys(width: width, page: .letters, upper: false, globe: false, bar: [])
        guard let page = keys.first(where: { $0.action == .page }) else { return [] }
        let top = KeyLayout.barTop + EmojiSearchBar.fieldHeight + 4 + EmojiSearchBar.resultsHeight + 4
        // normal-size keys at the bottom, as on the letters page; shorter only if the panel is too short for them
        let gap = KeyLayout.rowGap, keyHeight = min(KeyLayout.keyHeight, (height - 4 - top - 3 * gap) / 4)
        let keysTop = height - 4 - 4 * keyHeight - 3 * gap
        return keys.filter { $0.action != .emoji && $0.action != .mode }.map { k in
            let row = ((k.rect.minY - KeyLayout.rowsTop) / (KeyLayout.keyHeight + KeyLayout.rowGap)).rounded()
            var r = CGRect(x: k.rect.minX, y: keysTop + row * (keyHeight + gap), width: k.rect.width, height: keyHeight)
            if k.action == .space { r = CGRect(x: page.rect.maxX + KeyLayout.gap, y: r.minY, width: r.maxX - page.rect.maxX - KeyLayout.gap, height: r.height) }
            return Key(action: k.action, rect: r)
        }
    }

    /// The Khmer layout's letters take one row more; the Emoji panel (and its search) always has that height.
    var height: CGFloat { (showEmoji || layout == .khmer && page == .letters ? KeyLayout.khmerHeight : KeyLayout.height) + tipInset }

    /// The bar's rightmost slot: abc keeps the Latin while composing; idle, it switches layouts.
    var slotLabel: String { typed.isEmpty && layout == .sing ? "កខគ" : "abc" }
    /// Taps on the slot count 0.3 s after its label last changed: a quick double tap on abc only keeps the Latin.
    var slotReady: Bool { Date().timeIntervalSince(slotSince) > 0.3 }
    func slotChecked() {
        if slotLabel != slotShown { slotShown = slotLabel; slotSince = Date() }
    }

    /// Shift once; a quick second tap locks caps; tapping a lock (or a lone shift) turns it off.
    func shiftTapped() {
        let now = Date()
        defer { lastShiftTap = now; shiftChosen = true }
        switch shift {
        case .lock: shift = .off
        case .once: shift = capsLock && now.timeIntervalSince(lastShiftTap) < 0.4 ? .lock : .off
        case .off: shift = .once
        }
    }
}

/// The keyboard's root view; UIInputViewAudioFeedback is what lets playInputClick() make a sound.
private final class ClickInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
    override init(frame: CGRect, inputViewStyle: UIInputView.Style) {
        super.init(frame: frame, inputViewStyle: inputViewStyle)
        isMultipleTouchEnabled = true  // a second finger may land before the first lifts
        allowsSelfSizing = true  // sized by our height constraint, not a fixed system height that outranks it
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class KeyboardViewController: UIInputViewController {
    private let haptic = UIImpactFeedbackGenerator(style: .light)  // at half intensity: as soft as Apple's keyboard
    private let model = KeyboardModel()
    private var lexicon: [String] = []  // iOS's extra words for keyboards: contact names, text replacements
    private let touchLayer = TouchLayer()
    private var wordsAllowed = false  // English word suggestions: plain text fields that allow autocorrection
    private lazy var clipList: ClipList = {
        // the Keyboard's own sandbox, no App Group: nothing else can read it
        let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return ClipList(store: FileClipStore(url: (dir ?? FileManager.default.temporaryDirectory).appendingPathComponent("clips.json")))
    }()
    /// The Companion app's Clipboard history switch; readable only with Full Access.
    private var clipboardOn: Bool { hasFullAccess && ClipSettings.isOn(UserDefaults(suiteName: ClipSettings.group)) }
    private var heightConstraint: NSLayoutConstraint!
    private var contentTop: NSLayoutConstraint!  // the keys sit under the tip strip while a tip shows
    private static var sharedEngine: Engine?
    private static let engineQueue = Scheduler.background()  // the shared engine is not thread-safe: one queue for every controller
    private lazy var composer: Composer = {
        let userDir = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).path
        if userDir == nil { Logger(subsystem: "com.bayonlabs.typer.keyboard", category: "engine").error("no Application Support dir, Learning disabled") }
        // one engine per process: iOS makes a new controller each time the keyboard shows, and a second copy of the
        // data (~20 MB) while an old controller lingers gets the extension killed for memory in long sessions
        let engine = Self.sharedEngine ?? Engine(dataDir: Bundle.main.resourcePath! + "/data", userDir: userDir)
        Self.sharedEngine = engine
        // load failure: an empty Suggester, the keyboard still types Latin
        let suggester: Suggester = engine.loaded ? engine : NoSuggestions()
        let c = Composer(engine: suggester, proxy: ProxyAdapter { [unowned self] in textDocumentProxy }, scheduler: Self.engineQueue,
                         layout: UserDefaults.standard.string(forKey: "layout").flatMap(Composer.Layout.init) ?? .sing)
        c.onSuggestions = { [unowned self] in model.suggestions = composer.suggestions }  // results arrive after the key
        return c
    }()

    /// nil if the bundled data won't load: the emoji key then does nothing.
    private lazy var emojiCatalog: EmojiCatalog? = {
        let url = URL(fileURLWithPath: Bundle.main.resourcePath! + "/data/emoji.json")
        let max = EmojiCatalog.maxEmojiVersion(iOS: ProcessInfo.processInfo.operatingSystemVersion)
        return (try? Data(contentsOf: url)).flatMap { try? EmojiCatalog(data: $0, maxVersion: max, store: UserDefaultsEmojiStore(.standard)) }
    }()

    override func loadView() { view = ClickInputView(frame: .zero, inputViewStyle: .keyboard) }

    /// Key touch-down feedback. Both need Full Access; without it we stay silent.
    /// The app's haptic setting (0 off ... 4 strong; medium is Apple's own softness), read as the keyboard appears.
    private var hapticIntensity: CGFloat = 0.5
    private func readHaptic() {
        let level = UserDefaults(suiteName: "group.com.bayonlabs.typer")?.object(forKey: "haptic") as? Int ?? 2
        hapticIntensity = [0, 0.3, 0.5, 0.7, 0.9][min(max(level, 0), 4)]
    }

    /// The app's English typing switches (Auto-Capitalization and Auto-Correction start off); read as the keyboard appears.
    private var autoCapOn = false, autoCorrectOn = false, predictiveOn = true, periodOn = true
    private func readTyping() {
        let d = UserDefaults(suiteName: "group.com.bayonlabs.typer")
        func on(_ key: String, _ fallback: Bool = true) -> Bool { d?.object(forKey: key) as? Bool ?? fallback }
        autoCapOn = on("autoCap", false); autoCorrectOn = on("autoCorrect", false)  // off until turned on in the app
        predictiveOn = on("predictive"); periodOn = on("periodShortcut")
        model.capsLock = on("capsLock")
    }

    private func keyFeedback() {
        guard hasFullAccess else { return }
        if hapticIntensity > 0 { haptic.impactOccurred(intensity: hapticIntensity) }
        UIDevice.current.playInputClick()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let hosting = UIHostingController(
            rootView: KeyboardView(
                model: model,
                onCandidate: { [unowned self] in model.tipDone(.pick); handle(composer.candidateTapped($0)) },
                onLatin: { [unowned self] in handle(composer.rawLatin()) },
                onEnglishWord: { [unowned self] in englishWordTapped($0) },
                onSlot: { [unowned self] in slotTapped() },
                onClipboard: { [unowned self] in keyFeedback(); toggleClipboard() },
                onEmoji: { [unowned self] in emojiPicked($0) },
                onClip: { [unowned self] in clipPicked($0) },
                onClearClips: { [unowned self] in keyFeedback(); clipList.clearAll(); model.clips = clipList.list(now: Date()); updateFresh() },
                onPinClip: { [unowned self] c in
                    keyFeedback()
                    if c.isPinned { clipList.unpin(c.text, now: Date()) } else { clipList.pin(c.text, now: Date()) }
                    model.clips = clipList.list(now: Date())
                    updateFresh()
                },
                onHold: { [unowned self] in emojiHeld($0) },
                onSearch: { [unowned self] in keyFeedback(); model.emojiQuery = ""; model.emojiSearching = true },
                onGlobe: { [unowned self] in advanceToNextInputMode() },
                onLetters: { [unowned self] in keyFeedback(); model.showEmoji = false; model.page = .letters; refresh() },  // refresh: back to the layout's height
                onDelete: { [unowned self] in  // a grapheme, ZWJ emoji included; mid-phrase the Composer's
                    keyFeedback(); handle(composer.backspace(), else: { textDocumentProxy.deleteBackward() })
                }))
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        hosting.view.backgroundColor = .clear
        hosting.view.clipsToBounds = true  // nothing left drawn outside when the height shrinks (Khmer layout -> Latin)
        hosting.view.isMultipleTouchEnabled = true
        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        let layer = touchLayer
        layer.translatesAutoresizingMaskIntoConstraints = false
        layer.keys = { [unowned self] in model.keys(width: $0, height: $1) }
        layer.press = { [unowned self] in keyFeedback() }
        layer.fire = { [unowned self] in fire($0) }
        layer.pressedChanged = { [unowned self] in if model.pressed != $0 { model.pressed = $0 } }
        layer.canTrackpad = { [unowned self] in composer.typed.isEmpty }
        layer.cursorModeStarted = { [unowned self] in
            keyFeedback()
            withAnimation(.easeInOut(duration: 0.15)) { model.trackpad = true }
        }
        layer.cursorModeEnded = { [unowned self] in withAnimation(.easeInOut(duration: 0.15)) { model.trackpad = false } }
        layer.moveCursor = { [unowned self] in
            let t = textDocumentProxy
            // lines first, then clusters; the proxy's context lags a move, so a fast mixed sweep is approximate
            let v = $1 == 0 ? 0 : lineOffset(before: t.documentContextBeforeInput, after: t.documentContextAfterInput, lines: $1,
                                             wrap: wrapEstimate(t.documentContextBeforeInput))
            let h = cursorOffset(before: t.documentContextBeforeInput, after: t.documentContextAfterInput, clusters: $0)
            if v + h != 0 { t.adjustTextPosition(byCharacterOffset: v + h) }
        }
        layer.panelChanged = { [unowned self] in model.panel = $0; model.panelSelected = $1 }
        view.addSubview(layer)
        NSLayoutConstraint.activate([
            layer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            layer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            layer.topAnchor.constraint(equalTo: hosting.view.topAnchor),
            layer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        requestSupplementaryLexicon { [weak self] lex in self?.lexicon = lex.entries.map(\.documentText) }
        contentTop = hosting.view.topAnchor.constraint(equalTo: view.topAnchor, constant: model.tipInset)
        contentTop.isActive = true
        let strip = UIHostingController(rootView: TipStrip(model: model))
        strip.view.translatesAutoresizingMaskIntoConstraints = false
        strip.view.backgroundColor = .clear
        strip.view.isUserInteractionEnabled = false  // draws only
        addChild(strip)
        view.addSubview(strip.view)
        strip.didMove(toParent: self)
        NSLayoutConstraint.activate([
            strip.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            strip.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            strip.view.topAnchor.constraint(equalTo: view.topAnchor),
            strip.view.heightAnchor.constraint(equalToConstant: KeyboardModel.tipStrip),
        ])
        model.tipShownChanged = { [unowned self] in
            contentTop.constant = model.tipInset
            updateHeight()
        }
        heightConstraint = view.heightAnchor.constraint(equalToConstant: model.height)
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true
    }

    /// Near the screen edges iOS holds a touch's start back while it checks for a system edge swipe: a tap still
    /// lands (start and end arrive together) but a long-press opened late. Keys want touches at once.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    /// About how many clusters fit on one visual line of the host's field, which a keyboard can't see: the screen width over
    /// a typical glyph width (Khmer clusters run wider than Latin letters), less a margin for the field's insets.
    /// ponytail: a guess; up/down in wrapped text lands near, not exactly on, the column above.
    private func wrapEstimate(_ before: String?) -> Int {
        let khmer = (before ?? "").suffix(40).unicodeScalars.contains { (0x1780...0x17FF).contains($0.value) }
        return max(10, Int(view.bounds.width * 0.85 / (khmer ? 14 : 8.5)))
    }

    /// iOS can drop a height change made while the keyboard was resizing or off screen: re-assert it on every layout.
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        if heightConstraint != nil { updateHeight() }
    }

    /// A dropped change leaves the constant right but the view the old height, so re-asserting the constant does
    /// nothing: laid out short or tall, ask again on the next turn, once until it fits (no loop if iOS insists).
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if abs(view.bounds.height - model.height) <= 0.5 { retriedHeight = nil; return }
        guard view.window != nil, retriedHeight != model.height else { return }
        retriedHeight = model.height
        DispatchQueue.main.async { [weak self] in self?.updateHeight(force: true) }
    }
    private var retriedHeight: CGFloat?

    /// Sets the height constraint to `model.height`; `force` re-activates it so the host re-reads it even if unchanged.
    private func updateHeight(force: Bool = false) {
        if heightConstraint.constant != model.height { heightConstraint.constant = model.height }
        guard force else { return }
        heightConstraint.isActive = false
        heightConstraint.isActive = true
        view.setNeedsLayout()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.needsGlobe = needsInputModeSwitchKey
        if hasFullAccess { haptic.prepare() }
        readHaptic()
        readTyping()
        traitsChanged()
        noticeCopy()
        refresh()
        updateHeight(force: true)  // the constraint was made in viewDidLoad, before the host had sized the view
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        _ = composer.fieldEnded()
        model.showEmoji = false; model.emojiSearching = false; model.emojiQuery = ""  // reopens on the letters
        model.showClipboard = false
        freshTimer?.cancel()
        refresh()  // also restores the height
    }

    override func textDidChange(_ textInput: UITextInput?) {
        traitsChanged()
        noticeCopy()
        _ = composer.textChanged()
        refresh()
    }

    private func traitsChanged() {
        let t = textDocumentProxy
        let type: FieldType
        switch t.keyboardType {
        case .emailAddress: type = .email
        case .numberPad, .decimalPad, .phonePad, .numbersAndPunctuation, .asciiCapableNumberPad: type = .number
        default: type = .text
        }
        model.autoCap = switch t.autocapitalizationType ?? .sentences {
        case .none: .none
        case .words: .words
        case .allCharacters: .allCharacters
        default: .sentences
        }
        let rt = t.returnKeyType ?? .default
        model.returnProminent = rt != .default
        model.returnLabel = switch rt {
        case .go: "go"
        case .google, .search, .yahoo: "search"
        case .join: "join"
        case .next: "next"
        case .route: "route"
        case .send: "send"
        case .done: "done"
        case .emergencyCall: "emergency"
        case .continue: "continue"
        default: "return"
        }
        _ = composer.fieldTraitsChanged(secure: t.isSecureTextEntry ?? false, type: type)
        if clipboardOn { wiped = false } else if !wiped {  // switched off in the Companion app, or Full Access revoked: delete once
            clipList.wipe(); model.clips = []; model.fresh = nil; model.freshPending = false; pendingAt = nil; wiped = true
        }
        model.clipboardAllowed = clipboardOn && t.isSecureTextEntry != true
        wordsAllowed = type == .text && t.isSecureTextEntry != true && t.autocorrectionType != .no
    }

    /// A key fired by the touch layer.
    private func fire(_ action: KeyAction) {
        if model.emojiSearching { return searchKey(action) }
        if action != .clipboard { model.showClipboard = false }  // any other key closes the panel
        let undo = lastCorrection
        lastCorrection = nil  // only the very next key can undo it
        func type(_ c: String) { handle(composer.key(c), else: { typePlain(c) }) }
        switch action {
        case .char(let c), .punct(let c): type(c)
        case .space: type(" ")
        case .backspace: handle(composer.backspace(), else: { if !undoCorrection(undo) { textDocumentProxy.deleteBackward() } })
        case .returnKey: handle(composer.returnKey(), else: { textDocumentProxy.insertText("\n") })
        case .shift: model.shiftTapped()
        case .symbols: model.page = model.page == .numbers ? .symbols : .numbers
        case .page: model.page = model.page == .letters ? .numbers : .letters
        case .emoji: openEmoji()
        case .clipboard: toggleClipboard()
        case .fresh: if let t = model.fresh ?? readPending() { clipPicked(t) } else { updateFresh() }
        case .globe: advanceToNextInputMode()
        case .mode: modeTapped()
        case .slot: slotTapped()
        }
        updateHeight()
    }

    /// While searching, keys edit the query only; return and ABC go back to the grid.
    private func searchKey(_ action: KeyAction) {
        switch action {
        case .char(let c): model.emojiQuery += c
        case .space: model.emojiQuery += " "
        case .backspace: model.emojiQuery = String(model.emojiQuery.dropLast())
        case .returnKey, .page: model.emojiSearching = false
        default: break
        }
    }

    /// Swaps the keys for the Emoji panel. An open Phrase stays open: picked emoji ride along after it.
    private func openEmoji() {
        guard let catalog = emojiCatalog else { return }
        model.emojiSections = catalog.sections
        model.emojiTones = { [unowned catalog] in catalog.tones(for: $0) }
        model.emojiDisplay = { [unowned catalog] in catalog.display($0) }
        model.emojiSearch = { [unowned catalog] in catalog.search($0) }
        model.showEmoji = true
        refresh(afterKey: true)
    }

    /// Opens the Clipboard panel (committing the top Suggestion first, no learning) or closes it back to where the user was.
    private func toggleClipboard() {
        if model.showClipboard { model.showClipboard = false; return refresh(afterKey: true) }
        guard model.clipboardAllowed else { return }
        _ = composer.commitTop()
        noticeCopy(); _ = readPending(); updateFresh()
        model.clips = clipList.list(now: Date())
        model.showClipboard = true
        refresh(afterKey: true)
    }

    /// A Clip's text goes into the field as typed (never through the Composer) and the panel closes.
    private func clipPicked(_ text: String) {
        keyFeedback()
        textDocumentProxy.insertText(text)
        clipList.markUsed(text, now: Date())
        updateFresh()
        model.showClipboard = false
        refresh(afterKey: true)
    }

    /// The one place that decides when the Keyboard looks at the pasteboard: when it appears and on text input. It never reads
    /// the text (that triggers iOS's "Allow Paste" alert, #144), only notes that a new text copy is waiting; `readPending`
    /// reads it on the user's tap.
    private func noticeCopy() {
        defer { updateFresh() }
        guard clipboardOn else { return }
        let board = UIPasteboard.general
        let count = board.changeCount
        let seen = UserDefaults.standard.object(forKey: "clip.changeCount") as? Int  // the process may be new
        guard count != seen else { return }
        UserDefaults.standard.set(count, forKey: "clip.changeCount")
        guard seen != nil else { return }  // first run: whatever is on the clipboard was copied before Typer was looking
        let hidden: Set = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"]  // password managers
        guard board.hasStrings, textDocumentProxy.isSecureTextEntry != true, hidden.isDisjoint(with: board.types) else { return }
        pendingAt = Date()
    }

    /// When the unread copy was noticed; kept in the Keyboard's defaults so it survives the process being killed.
    private var pendingAt: Date? {
        get { UserDefaults.standard.object(forKey: "clip.pendingAt") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "clip.pendingAt") }
    }

    /// Reads the waiting copy (the user's intent: the alert may appear) into the list; returns its text, nil if none or denied.
    private func readPending() -> String? {
        guard clipboardOn, pendingAt != nil else { return nil }
        pendingAt = nil
        guard let text = UIPasteboard.general.string else { return nil }
        clipList.add(text, now: Date())
        return text
    }

    /// Offers the waiting copy as "Paste", or the newest unpasted Clip, for its first minute; then back to punctuation.
    private func updateFresh() {
        let now = Date()
        var age = pendingAt.map { now.timeIntervalSince($0) }
        model.freshPending = model.clipboardAllowed && (age ?? .infinity) < ClipList.freshFor
        let c = model.clipboardAllowed && !model.freshPending ? clipList.fresh(now: now) : nil
        model.fresh = c?.text
        if let c { age = now.timeIntervalSince(c.at) }
        freshTimer?.cancel()
        guard let age, model.freshPending || c != nil else { return }
        let t = DispatchWorkItem { [weak self] in self?.updateFresh(); self?.refresh() }  // refresh redraws the strip without it
        freshTimer = t
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, ClipList.freshFor - age) + 0.1, execute: t)
    }
    private var freshTimer: DispatchWorkItem?
    private var englishTimer: DispatchWorkItem?
    private var wiped = false

    /// An emoji's skin tones in the keyboard's long-press panel, as on a Khmer key: the highlighted one goes in on release.
    private func emojiHeld(_ h: EmojiHold) {
        switch h {
        case .began(let options, let current, let cell):
            let p = LongPressPanel(options: options, above: view.convert(cell, from: nil), width: view.bounds.width)
            model.panel = p
            model.panelSelected = options.firstIndex(of: current) ?? 0
            keyFeedback()
        case .moved(let at):
            if let p = model.panel { model.panelSelected = p.index(at: view.convert(at, from: nil).x) }
        case .ended:
            if let p = model.panel, p.options.indices.contains(model.panelSelected) { emojiPicked(p.options[model.panelSelected]) }
            model.panel = nil
        case .cancelled:
            model.panel = nil
        }
    }

    private func emojiPicked(_ e: String) {
        keyFeedback()
        handle(composer.key(e), else: { textDocumentProxy.insertText(e) })
        emojiCatalog?.pick(e)
    }

    /// While a Phrase is open the slot keeps the Latin; idle, it switches layouts and shows the letters.
    private func slotTapped() {
        guard model.slotReady else { return }
        if composer.isComposing { return handle(composer.rawLatin()) }
        if composer.switchLayout() {
            UserDefaults.standard.set(composer.chosen.rawValue, forKey: "layout")
            model.page = .letters; model.shift = .off
            model.tipDone(.layout)
        }
        refresh(afterKey: true)
    }

    /// Switching mode never turns shift on: the keys stay as they are until the next letter.
    private func modeTapped() {
        _ = composer.toggleMode()
        model.tipDone(.mode)
        if model.shift == .once { model.shift = .off }
        model.shiftChosen = true
        refresh()
    }

    /// English words in a field that wants them: the bar's suggestions and autocorrect.
    private var englishOn: Bool { composer.layout == .sing && composer.mode == "EN" && wordsAllowed }

    /// A key the Composer let through. In English: double space types ". ", and space or . , ! ? first autocorrects the word.
    private func typePlain(_ c: String) {
        let t = textDocumentProxy
        guard englishOn else { return t.insertText(c) }
        let before = t.documentContextBeforeInput
        if c == " ", periodOn, AutoCorrect.periodShortcut(before: before) {
            t.deleteBackward()
            return t.insertText(". ")
        }
        if autoCorrectOn, c.count == 1, " .,!?".contains(c),
           let fix = AutoCorrect.correction(before: before, lexicon: lexicon, rejected: rejected, guess: Self.guess) {
            let word = AutoCorrect.word(before: before)
            for _ in word { t.deleteBackward() }
            t.insertText(fix + c)
            lastCorrection = (word, fix + c)
            return
        }
        t.insertText(c)
    }

    /// The last autocorrect, as (typed word, what replaced it incl. the space or punctuation), while backspace can undo it.
    private var lastCorrection: (word: String, typed: String)?
    /// Words whose correction was undone; never corrected again while the keyboard lives.
    private var rejected: Set<String> = []

    /// Backspace right after an autocorrect puts the typed word back (without the space). False if there's nothing to undo.
    private func undoCorrection(_ undo: (word: String, typed: String)?) -> Bool {
        let t = textDocumentProxy
        guard let undo, t.documentContextBeforeInput?.hasSuffix(undo.typed) == true else { return false }
        for _ in undo.typed { t.deleteBackward() }
        t.insertText(undo.word)
        rejected.insert(undo.word.lowercased())
        return true
    }

    /// If the Composer declined the key, do the normal thing.
    private func handle(_ consumed: Bool, else fallback: () -> Void = {}) {
        if !consumed { fallback() }
        refresh(afterKey: true)
    }

    private func refresh(afterKey: Bool = false) {
        let english = composer.layout == .sing && composer.mode == "EN"
        let before = english ? textDocumentProxy.documentContextBeforeInput : nil  // only English needs it: skip the IPC read
        updateEnglishWords()
        touchLayer.likely = english && wordsAllowed ? Self.nextLetters(before: before) : [:]
        model.typed = composer.typed
        model.suggestions = composer.suggestions
        if composer.typed.isEmpty { model.showAll = false }
        if !model.clipboardAllowed || !composer.typed.isEmpty || model.englishWords.contains(where: { !$0.isEmpty }) { model.showClipboard = false }  // a word being typed closes it
        model.mode = composer.mode
        model.layout = composer.layout
        model.layoutForced = composer.layoutForced
        model.canToggle = composer.canToggle
        if afterKey { model.shiftChosen = false }
        if model.shift != .lock && !model.shiftChosen {  // a typed key or a field change re-decides shift, like Apple's
            model.shift = composer.layout == .sing  // no auto-cap on the Khmer layout
                && AutoCap.shouldShift(before: before, kind: autoCapOn ? model.autoCap : .none, khmerMode: !english) ? .once : .off
        }
        model.slotChecked()
        let idle = !model.showEmoji && !model.emojiSearching && !model.showClipboard && !model.showAll && model.page == .letters
        model.updateTip(Tip.Context(idle: idle, composing: !composer.typed.isEmpty, suggestions: composer.suggestions.count, sing: composer.layout == .sing))
        updateHeight()
    }
}

extension KeyboardViewController {
    /// The bar's English words follow typing after a short pause (the latest request wins); the old ones stay until then,
    /// so the bar doesn't flicker on every key. Autocorrect itself never waits for this: it reads the word on the key.
    fileprivate func updateEnglishWords() {
        englishTimer?.cancel()
        guard englishOn, predictiveOn else { model.englishWords = []; model.correction = nil; return }
        // the word bar stays up between words, like iOS: blank slots, never a flash to the punctuation bar
        if model.englishWords.isEmpty { model.englishWords = [""] }
        let t = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let before = textDocumentProxy.documentContextBeforeInput
            let fix = autoCorrectOn ? AutoCorrect.correction(before: before, lexicon: lexicon, rejected: rejected, guess: Self.guess) : nil
            let found = Self.englishWords(before: before, lexicon: lexicon, correction: fix)
            let words = found.isEmpty ? [""] : found
            if words != model.englishWords { model.englishWords = words }
            if model.correction != fix { model.correction = fix }
        }
        englishTimer = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: t)
    }

    /// The word you were typing becomes the tapped one, then a space; index 0 keeps it as typed.
    fileprivate func englishWordTapped(_ i: Int) {
        let words = model.englishWords
        // the words may be a pause behind the text: only replace the word they were made for
        guard i < words.count, AutoCorrect.word(before: textDocumentProxy.documentContextBeforeInput).hasSuffix(words[0]) else { return }
        lastCorrection = nil
        if i > 0 {
            for _ in words[0] { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(words[i])
        }
        textDocumentProxy.insertText(" ")
        refresh(afterKey: true)
    }

    private static let checker = UITextChecker()

    /// The word being typed's likely next letters, from iOS's English completions, the first ones weighing most.
    /// No word yet: no bias.
    static func nextLetters(before: String?) -> [String: Double] {
        guard let before else { return [:] }
        let word = String(before.reversed().prefix { $0.isLetter || $0 == "'" }.reversed())
        guard !word.isEmpty else { return [:] }
        let range = NSRange(location: 0, length: (word as NSString).length)
        var out: [String: Double] = [:]
        for (i, c) in (checker.completions(forPartialWordRange: range, in: word, language: "en_US") ?? []).prefix(20).enumerated() {
            guard c.count > word.count else { continue }
            out[String(c[c.index(c.startIndex, offsetBy: word.count)]).lowercased(), default: 0] += 1 / Double(i + 1)
        }
        return out
    }

    /// iOS's best fix for a misspelled word; nil if it's spelled right or iOS has none.
    static func guess(_ word: String) -> String? {
        let range = NSRange(location: 0, length: (word as NSString).length)
        guard checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: "en_US").location != NSNotFound
        else { return nil }
        return checker.guesses(forWordRange: range, in: word, language: "en_US")?.first
    }

    /// [typed, best, second] from iOS's English dictionary (and your contacts and text replacements), or [] if no help.
    /// Completions, most likely first; a spelling fix only when nothing completes the word. An autocorrect comes first.
    static func englishWords(before: String?, lexicon: [String], correction: String?) -> [String] {
        guard let before else { return [] }
        let word = String(before.reversed().prefix { $0.isLetter || $0 == "'" }.reversed())
        guard !word.isEmpty, word != "'" else { return [] }
        let range = NSRange(location: 0, length: (word as NSString).length)
        let lower = word.lowercased()
        var found = (correction.map { [$0] } ?? []) + lexicon.filter { $0.count > word.count && $0.lowercased().hasPrefix(lower) }.prefix(1).map { $0 }
        found += checker.completions(forPartialWordRange: range, in: word, language: "en_US") ?? []
        // a half-typed word looks misspelled ("hel"), so spelling fixes only when nothing completes it ("teh" -> the)
        if found.isEmpty,
           checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: "en_US").location != NSNotFound {
            found += checker.guesses(forWordRange: range, in: word, language: "en_US") ?? []
        }
        var seen: Set<String> = [lower]
        let capital = word.first?.isUppercase == true
        let picks = found.compactMap { w -> String? in
            let w = capital ? w.prefix(1).uppercased() + w.dropFirst() : w
            return seen.insert(w.lowercased()).inserted ? w : nil
        }.prefix(2)
        return picks.isEmpty ? [] : [word] + picks
    }
}

private final class NoSuggestions: Suggester {
    func suggest(_ input: String, _ k: Int) -> [String] { [] }
    func pick(_ input: String, _ index: Int) {}
}
