import Foundation
import XCTest

@testable import TyperCore

/// A text field: `before` + `selection` + `after`, the caret (or the selection) between `before` and `after`; the
/// last `marked` characters of `before` and the first `markedAfter` of `after` are marked (the caret sits inside the
/// marked text when `markedAfter` > 0).
final class FakeProxy: TextProxy {
    var before = ""
    var selection = ""
    var after = ""
    var marked = 0
    var markedAfter = 0
    var contextHasMarked = true  // whether the host counts marked text as before the caret
    var scalarDelete = false  // hosts whose deleteBackward removes one scalar, not a cluster
    var contextNil = false  // hosts that never report context
    var smartDelete = false  // hosts whose delete of a selection after a space takes the space too
    /// A late echo: the host reports this old context (and an empty field for an empty one) instead of the real one.
    var echo: (before: String, after: String)?
    var doc: String { before + selection + after }
    var hasText: Bool { echo.map { !($0.before + $0.after).isEmpty } ?? !doc.isEmpty }
    var markedText: String { String(before.suffix(marked)) + String(after.prefix(markedAfter)) }

    var documentContextBeforeInput: String? {
        if let echo { return echo.before.isEmpty ? nil : echo.before }
        return contextNil ? nil : contextHasMarked ? before : String(before.dropLast(marked))
    }
    var documentContextAfterInput: String? {
        if let echo { return echo.after.isEmpty ? nil : echo.after }
        return contextNil ? nil : contextHasMarked ? after : String(after.dropFirst(markedAfter))
    }
    var selectedText: String? { contextNil || selection.isEmpty || echo != nil ? nil : selection }
    /// Like UIKit: a selection collapses to its end first.
    func adjustTextPosition(byCharacterOffset offset: Int) {
        before += selection
        selection = ""
        marked = 0
        markedAfter = 0
        if offset > 0 { moveCaretRight(offset) } else if offset < 0 { moveCaretLeft(-offset) }
    }
    /// Takes the marked text out of the field.
    private func dropMarked() {
        before.removeLast(marked)
        after.removeFirst(markedAfter)
        marked = 0
        markedAfter = 0
    }
    func setMarkedText(_ text: String) { setMarkedText(text, caret: text.count) }
    func setMarkedText(_ text: String, caret: Int) {
        dropMarked()
        before += text.prefix(caret)
        after = String(text.dropFirst(caret)) + after
        marked = caret
        markedAfter = text.count - caret
    }
    func unmarkText() { marked = 0; markedAfter = 0 }
    func insertText(_ text: String) {
        dropMarked()  // like UIKit: inserting replaces the marked text, or the selection
        selection = ""
        before += text
    }
    func deleteBackward() {
        if !selection.isEmpty {  // one delete removes a whole selection
            if smartDelete && before.hasSuffix(" ") { before.removeLast() }
            selection = ""
            return
        }
        guard !before.isEmpty else { return }
        if scalarDelete {
            before = String(String.UnicodeScalarView(before.unicodeScalars.dropLast()))
        } else {
            before.removeLast()
        }
        marked = max(0, marked - 1)
    }
    /// The host empties the field itself, marked text and all (a Send button).
    func clear() { before = ""; selection = ""; after = ""; marked = 0; markedAfter = 0 }
    /// The user taps `n` characters to the left; the host keeps the marked text as plain text.
    func moveCaretLeft(_ n: Int) {
        marked = 0
        markedAfter = 0
        after = selection + after
        selection = ""
        after = String(before.suffix(n)) + after
        before.removeLast(n)
    }
    /// The user taps `n` characters to the right.
    func moveCaretRight(_ n: Int) {
        marked = 0
        markedAfter = 0
        before += selection
        selection = ""
        before += after.prefix(n)
        after.removeFirst(n)
    }
    /// The user selects the `n` characters before the caret.
    func selectLeft(_ n: Int) {
        marked = 0
        markedAfter = 0
        selection = String(before.suffix(n)) + selection
        before.removeLast(n)
    }
    /// The user selects the whole field.
    func selectAll() {
        marked = 0
        markedAfter = 0
        selection = doc
        before = ""
        after = ""
    }
    /// The user taps `position` characters into the marked text; it stays marked, the caret moves inside it.
    func caretInMarked(_ position: Int) {
        let text = markedText
        dropMarked()
        before += text.prefix(position)
        after = String(text.dropFirst(position)) + after
        marked = position
        markedAfter = text.count - position
    }
}

/// The real engine, counting calls.
final class Spy: Suggester {
    let engine: Engine
    var suggests = 0
    var picks: [String] = []
    init(_ engine: Engine) { self.engine = engine }
    func suggest(_ input: String, _ k: Int) -> [String] {
        suggests += 1
        return engine.suggest(input, k)
    }
    func pick(_ input: String, _ index: Int) {
        picks.append(input)
        engine.pick(input, index)
    }
}

/// A throwaway UserDefaults, so the saved EN mode never leaks between tests or into the app group.
final class TestDefaults {
    let name = "typer-tests-\(UUID())"
    lazy var defaults = UserDefaults(suiteName: name)!
    deinit { UserDefaults().removePersistentDomain(forName: name) }
}

/// Holds engine jobs and main hops until the test runs them, to play out any ordering.
final class ManualScheduler {
    var engine: [() -> Void] = []
    var main: [() -> Void] = []
    lazy var scheduler = Scheduler(
        async: { [unowned self] in engine.append($0) },
        sync: { $0() },
        main: { [unowned self] in main.append($0) })
    func runEngine(_ i: Int) { engine[i]() }
    func runMain() { let m = main; main = []; m.forEach { $0() } }
    func runAll() { engine.forEach { $0() }; runMain() }
}

/// Runs every case of fixtures/composer.json, the Composer behaviour shared with Android (docs/adr/0001).
/// The Kotlin runner (android/app/src/test/.../ComposerFixtureTest.kt) reads the same file.
final class ComposerTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).appendingPathComponent("../../../../..").standardized
    static let dataDir = root.appendingPathComponent("data/out").path

    func testFixtures() throws {
        let file = Self.root.appendingPathComponent("fixtures/composer.json")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let cases = try XCTUnwrap(json["cases"] as? [[String: Any]])
        XCTAssertGreaterThan(cases.count, 30)
        for c in cases where (c["platforms"] as? [String])?.contains("ios") ?? true {
            let name = c["name"] as? String ?? "?"
            try XCTContext.runActivity(named: name) { _ in try FixtureRun(c, name: name).run() }
        }
    }
}

/// The Khmer layout (#130). iOS only for now: the shared fixtures gain these when Android has the layout.
final class LayoutTests: XCTestCase {
    let userDir = FileManager.default.temporaryDirectory.appendingPathComponent("typer-ios-\(UUID())")
    let proxy = FakeProxy()
    var spy: Spy!
    var composer: Composer!
    var store = TestDefaults()

    override func setUp() {
        spy = Spy(Engine(dataDir: ComposerTests.dataDir, userDir: userDir.path))
        store = TestDefaults()
        composer = Composer(engine: spy, proxy: proxy, scheduler: .immediate, defaults: store.defaults)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: userDir) }

    func testSwitchesWhenIdleNotWhileAPhraseIsOpen() {
        XCTAssertEqual(composer.layout, .sing)
        XCTAssertTrue(composer.key("k"))
        XCTAssertFalse(composer.canSwitchLayout)
        XCTAssertFalse(composer.switchLayout())
        XCTAssertEqual(composer.layout, .sing)
        XCTAssertTrue(composer.rawLatin())
        XCTAssertTrue(composer.canSwitchLayout)
        XCTAssertTrue(composer.switchLayout())
        XCTAssertEqual(composer.layout, .khmer)
        XCTAssertEqual(proxy.doc, "k")
    }

    private func khmerBackspaces(_ text: String, scalarDelete: Bool, nilContext: Bool = false) -> [String] {
        proxy.scalarDelete = scalarDelete
        XCTAssertTrue(composer.switchLayout())
        proxy.before = text
        proxy.contextNil = nilContext
        var out: [String] = []
        while !proxy.doc.isEmpty {
            if !composer.backspace() { proxy.deleteBackward() }
            out.append(proxy.doc)
        }
        return out
    }

    func testKhmerBackspaceRemovesOneScalarPerPress() {
        for scalar in [false, true] {
            XCTAssertEqual(khmerBackspaces("គ្រូ", scalarDelete: scalar), ["គ្រ", "គ្", "គ", ""])
            setUp()
        }
    }

    func testKhmerBackspaceTakesTwoPressesForVowelPlusNikahit() {
        for scalar in [false, true] {
            XCTAssertEqual(khmerBackspaces("កុំ", scalarDelete: scalar), ["កុ", "ក", ""])
            setUp()
        }
        XCTAssertEqual(khmerBackspaces("សួស្តី", scalarDelete: false).first, "សួស្ត")
    }

    func testKhmerBackspaceWithoutContextFallsBackToDeleteBackward() {
        XCTAssertEqual(khmerBackspaces("គ្រូ", scalarDelete: false, nilContext: true), ["គ្", ""])  // host deletes whole clusters
    }

    func testKhmerLayoutTypesStraightIntoTheField() {
        XCTAssertTrue(composer.switchLayout())
        for k in ["ក", "ុំ", " ", "ា", "a"] { XCTAssertTrue(composer.key(k)) }
        XCTAssertEqual(proxy.doc, "កុំ ាa")
        XCTAssertEqual(proxy.marked, 0)
        XCTAssertEqual(composer.typed, "")
        XCTAssertEqual(composer.suggestions, [])
        XCTAssertEqual(spy.suggests, 0)
        XCTAssertEqual(spy.picks, [])
        XCTAssertTrue(composer.canSwitchLayout)
    }

    func testForcedFieldsUseSingAndRestoreOnLeaving() {
        XCTAssertTrue(composer.switchLayout())
        for (secure, type) in [(true, FieldType.text), (false, .email), (false, .number)] {
            _ = composer.fieldTraitsChanged(secure: secure, type: type)
            XCTAssertEqual(composer.layout, .sing)
            XCTAssertEqual(composer.chosen, .khmer)  // forcing never overwrites it
            XCTAssertFalse(composer.canSwitchLayout)
            XCTAssertFalse(composer.switchLayout())
            XCTAssertEqual(composer.chosen, .khmer)
            _ = composer.fieldTraitsChanged(secure: false, type: .text)
            XCTAssertEqual(composer.layout, .khmer)
            XCTAssertTrue(composer.canSwitchLayout)
        }
    }

    func testStartsOnTheRememberedLayout() {
        composer = Composer(engine: spy, proxy: proxy, scheduler: .immediate, layout: .khmer, defaults: store.defaults)
        XCTAssertEqual(composer.layout, .khmer)
        XCTAssertTrue(composer.key("ក"))
        XCTAssertEqual(proxy.doc, "ក")
    }

    func testSwitchingBackComposesSingAgain() {
        XCTAssertTrue(composer.switchLayout())
        XCTAssertTrue(composer.key("ក"))
        XCTAssertTrue(composer.switchLayout())
        XCTAssertEqual(composer.layout, .sing)
        XCTAssertTrue(composer.key("k"))
        XCTAssertEqual(composer.typed, "k")
        XCTAssertEqual(proxy.markedText, "k")
        XCTAssertEqual(proxy.doc, "កk")
    }

    func testMultiCodePointKeysTypeTheirWholeSequenceInOneTap() {
        XCTAssertTrue(composer.switchLayout())
        let keys = (KhmerKeys.base + KhmerKeys.shift).joined().filter { $0.unicodeScalars.count > 1 }
        XCTAssertEqual(Set(keys), ["ុំ", "ាំ", "េះ", "ុះ"])
        for k in keys { XCTAssertTrue(composer.key(k)) }
        XCTAssertEqual(Array(proxy.doc.unicodeScalars), Array(keys.joined().unicodeScalars))
    }
}

/// The host clears the field (Send) and the EN mode that outlives the keyboard process.
final class HostTests: XCTestCase {
    let userDir = FileManager.default.temporaryDirectory.appendingPathComponent("typer-ios-\(UUID())")
    let proxy = FakeProxy()
    let store = TestDefaults()
    var spy: Spy!

    override func setUp() { spy = Spy(Engine(dataDir: ComposerTests.dataDir, userDir: userDir.path)) }
    override func tearDown() { try? FileManager.default.removeItem(at: userDir) }

    func make(usesMarkedText: Bool = true) -> Composer {
        Composer(engine: spy, proxy: proxy, usesMarkedText: usesMarkedText, scheduler: .immediate, defaults: store.defaults)
    }

    func testSendClearingTheFieldDropsThePhrase() {
        for (contextHasMarked, usesMarkedText) in [(true, true), (false, true), (true, false)] {
            proxy.clear()
            proxy.contextHasMarked = contextHasMarked
            let composer = make(usesMarkedText: usesMarkedText)
            for c in "knhom" { XCTAssertTrue(composer.key(String(c))) }
            XCTAssertFalse(composer.textChanged())  // its own echo
            proxy.clear()
            XCTAssertTrue(composer.textChanged())
            XCTAssertFalse(composer.isComposing)
            XCTAssertEqual(proxy.doc, "")  // nothing re-inserted
            XCTAssertTrue(composer.key("t"))
            XCTAssertEqual(composer.typed, "t")
            XCTAssertEqual(proxy.doc, "t")
        }
    }

    func testClearedWithoutTextDidChangeStillStartsFresh() {
        let composer = make()
        for c in "knhom" { XCTAssertTrue(composer.key(String(c))) }
        proxy.clear()
        XCTAssertTrue(composer.key("t"))
        XCTAssertEqual(proxy.doc, "t")
    }

    func testHostWithoutContextStillComposes() {
        proxy.contextNil = true
        let composer = make()
        for c in "knhom" {
            XCTAssertTrue(composer.key(String(c)))
            XCTAssertFalse(composer.textChanged())
        }
        XCTAssertEqual(composer.typed, "knhom")
        XCTAssertEqual(proxy.markedText, "knhom")
    }

    func testEmojiRidesAlongAfterThePhrase() {
        let composer = make()
        for c in "knhom " { XCTAssertTrue(composer.key(String(c))) }
        XCTAssertTrue(composer.key("😀"))
        XCTAssertTrue(composer.key("👍🏽"))
        XCTAssertEqual(proxy.markedText, "knhom 😀👍🏽")
        XCTAssertEqual(composer.typed, "knhom ")
        XCTAssertFalse(composer.textChanged())  // its own echo
        XCTAssertTrue(composer.backspace())  // one emoji at a time
        XCTAssertEqual(proxy.markedText, "knhom 😀")
        let picked = composer.suggestions.count > 1 ? 1 : 0
        let choice = composer.suggestions[picked]
        XCTAssertTrue(composer.candidateTapped(picked))
        XCTAssertEqual(proxy.doc, choice + " 😀")
        XCTAssertEqual(proxy.marked, 0)
        XCTAssertEqual(spy.picks, ["knhom "])
    }

    func testAKeyAfterTheEmojiCommitsTheTopAndStartsAfresh() {
        let composer = make()
        for c in "knhom" { XCTAssertTrue(composer.key(String(c))) }
        let top = composer.suggestions[0]
        XCTAssertTrue(composer.key("😀"))
        XCTAssertTrue(composer.key("t"))
        XCTAssertEqual(proxy.doc, top + "😀t")
        XCTAssertEqual(composer.typed, "t")
        XCTAssertEqual(spy.picks, [])
        XCTAssertTrue(composer.rawLatin())
    }

    func testSpaceAfterTheEmojiKeepsThePhraseOpen() {
        let composer = make()
        for c in "knhom" { XCTAssertTrue(composer.key(String(c))) }
        let top = composer.suggestions[0]
        XCTAssertTrue(composer.key("😀"))
        XCTAssertTrue(composer.key(" "))
        XCTAssertEqual(proxy.markedText, "knhom😀 ")
        XCTAssertTrue(composer.isComposing)
        XCTAssertTrue(composer.backspace())
        XCTAssertEqual(proxy.markedText, "knhom😀")
        XCTAssertTrue(composer.key(" "))
        XCTAssertTrue(composer.key(" "))  // double space inserts the top, the space already rode along
        XCTAssertEqual(proxy.doc, top + "😀 ")
        XCTAssertFalse(composer.isComposing)
        XCTAssertEqual(spy.picks, ["knhom"])
    }

    func testDoubleSpaceInsertsTheTopSuggestion() {
        let composer = make()
        for c in "knhom tov " { XCTAssertTrue(composer.key(String(c))) }
        let top = composer.suggestions[0]
        XCTAssertTrue(composer.key(" "))
        XCTAssertEqual(proxy.doc, top + " ")
        XCTAssertEqual(proxy.marked, 0)
        XCTAssertFalse(composer.isComposing)
        XCTAssertEqual(spy.picks, ["knhom tov "])  // learned like a tap
        XCTAssertFalse(composer.key(" "))  // idle space passes through
    }

    func testEmojiCommitsFirstWithoutMarkedText() {
        let composer = make(usesMarkedText: false)
        for c in "knhom" { XCTAssertTrue(composer.key(String(c))) }
        let top = composer.suggestions[0]
        XCTAssertFalse(composer.key("😀"))  // the keyboard inserts it after the commit
        proxy.insertText("😀")
        XCTAssertEqual(proxy.doc, top + "😀")
    }

    func testEnglishModeSticksAcrossLaunches() {
        let composer = make()
        XCTAssertEqual(composer.mode, "ខ")
        XCTAssertTrue(composer.toggleMode())
        XCTAssertEqual(make().mode, "EN")  // a new keyboard process, another app
        XCTAssertTrue(make().toggleMode())
        XCTAssertEqual(composer.mode, "ខ")
    }

    func testForcedFieldsDontOverwriteTheSavedMode() {
        let composer = make()
        _ = composer.fieldTraitsChanged(secure: true, type: .text)
        XCTAssertEqual(composer.mode, "EN")
        XCTAssertEqual(make().mode, "ខ")
    }
}

/// One fixture case: a fresh user dir, a fake field, the real engine behind a spy, the Composer in Khmer mode.
private final class FixtureRun {
    let steps: [[String: Any]]
    let name: String
    let userDir = FileManager.default.temporaryDirectory.appendingPathComponent("typer-ios-\(UUID())")
    var proxy = FakeProxy()
    var spy: Spy!
    var composer: Composer!
    var manual: ManualScheduler?
    var published = 0
    var saved: [String: Any] = [:]
    var where_ = ""
    let store = TestDefaults()

    init(_ c: [String: Any], name: String) {
        steps = c["steps"] as? [[String: Any]] ?? []
        self.name = name
    }

    func make(dataDir: String = ComposerTests.dataDir, usesMarkedText: Bool = true) {
        spy = Spy(Engine(dataDir: dataDir, userDir: userDir.path))
        manual = nil
        composer = Composer(engine: spy, proxy: proxy, usesMarkedText: usesMarkedText, scheduler: .immediate,
                            defaults: store.defaults)
    }

    func run() throws {
        make()
        defer { try? FileManager.default.removeItem(at: userDir) }
        XCTAssertTrue(spy.engine.loaded, "no engine data: run python3 data/build.py")
        for (i, s) in steps.enumerated() {
            where_ = "\(name), step \(i + 1) \(s["op"] ?? "")"
            try step(s)
        }
    }

    func type(_ s: String) {
        for c in s where !composer.key(String(c)) { proxy.insertText(String(c)) }
    }

    var picksFile: String { (try? String(contentsOf: userDir.appendingPathComponent("picks.tsv"), encoding: .utf8)) ?? "" }
    var settings: Settings { Settings(userDir: userDir.path) }

    func field(_ s: String) -> FieldType {
        switch s {
        case "email": .email
        case "number": .number
        default: .text
        }
    }

    func step(_ s: [String: Any]) throws {
        let op = s["op"] as! String
        func str(_ k: String) -> String { s[k] as! String }
        func int(_ k: String) -> Int { (s[k] as! NSNumber).intValue }
        func bool(_ k: String) -> Bool { (s[k] as! NSNumber).boolValue }
        var consumed: Bool?
        switch op {
        case "type": type(str("text"))
        case "key": consumed = composer.key(str("text"))
        case "backspace": if !composer.backspace() { proxy.deleteBackward() }
        case "return": if !composer.returnKey() { proxy.insertText("\n") }
        case "composerBackspace": consumed = composer.backspace()
        case "returnKey": consumed = composer.returnKey()
        case "commitTop": consumed = composer.commitTop()
        case "rawLatin": consumed = composer.rawLatin()
        case "toggle": consumed = composer.toggleMode()
        case "textChanged": consumed = composer.textChanged()
        case "fieldEnded": consumed = composer.fieldEnded()
        case "tap":
            let index: Int
            if s["index"] != nil { index = int("index") }
            else if let k = s["saved"] as? String { index = saved[k] as! Int }
            else { index = try XCTUnwrap(composer.suggestions.firstIndex(of: str("text")), where_) }
            consumed = composer.candidateTapped(index)
        case "traits": consumed = composer.fieldTraitsChanged(secure: bool("secure"), type: field(str("field")))
        case "moveCaretLeft": proxy.moveCaretLeft(int("n"))
        case "moveCaretRight": proxy.moveCaretRight(int("n"))
        case "selectLeft": proxy.selectLeft(int("n"))
        case "selectAll": proxy.selectAll()
        case "echo":
            proxy.echo = (str("before"), str("after"))
            consumed = composer.textChanged()
            proxy.echo = nil
        case "caretMoved":
            proxy.caretInMarked(int("position"))
            consumed = composer.caretMoved(int("position"))
        case "moveCaret": consumed = composer.moveCaret(by: int("by"))
        case "setBefore": proxy.before = str("text"); proxy.marked = 0
        case "proxy":
            if s["contextHasMarked"] != nil { proxy.contextHasMarked = bool("contextHasMarked") }
            if s["contextNil"] != nil { proxy.contextNil = bool("contextNil") }
            if s["smartDelete"] != nil { proxy.smartDelete = bool("smartDelete") }
        case "remake":
            make(dataDir: (s["missingData"] as? Bool) == true ? "/nonexistent" : ComposerTests.dataDir,
                 usesMarkedText: (s["usesMarkedText"] as? Bool) ?? true)
        case "manual":
            let m = ManualScheduler()
            manual = m
            composer = Composer(engine: spy, proxy: proxy, scheduler: m.scheduler, defaults: store.defaults)
            composer.onSuggestions = { [unowned self] in published += 1 }
        case "runEngine": manual!.runEngine(int("index"))
        case "runMain": manual!.runMain()
        case "runAll": manual!.runAll()
        case "otherToggle": consumed = Composer(engine: spy, proxy: FakeProxy(), scheduler: .immediate, defaults: store.defaults).toggleMode()
        case "otherMode": XCTAssertEqual(Composer(engine: spy, proxy: proxy, scheduler: .immediate, defaults: store.defaults).mode, str("expect"), where_)
        case "setting": try settings.set(str("name"), bool("on"))
        case "doubleSpacePick": composer.doubleSpacePick = bool("on")
        case "writeUserFile":
            try FileManager.default.createDirectory(at: userDir, withIntermediateDirectories: true)
            try str("content").write(to: userDir.appendingPathComponent(str("name")), atomically: true, encoding: .utf8)
        case "resetLearning": try spy.engine.resetLearning()
        case "engineSuggest": XCTAssertEqual(spy.engine.suggest(str("input"), int("k")), s["expect"] as! [String], where_)
        case "enginePick": spy.engine.pick(str("input"), int("index"))
        case "saveFirst": saved[str("as")] = composer.suggestions[0]
        case "saveSuggestions": saved[str("as")] = composer.suggestions
        case "saveIndex": saved[str("as")] = try XCTUnwrap(composer.suggestions.firstIndex(of: str("of")), where_)
        case "saveEngine": saved[str("as")] = spy.engine.suggest(str("input"), 9)
        case "saveSuggests": saved[str("as")] = spy.suggests
        case "check": break
        default: XCTFail("unknown op \(op)")
        }
        if let want = s["consumed"] as? NSNumber { XCTAssertEqual(consumed, want.boolValue, "\(where_): consumed") }
        if let e = s["expect"] as? [String: Any] { try expect(e) }
    }

    /// "{name}" -> a saved string (or a saved list's first item).
    func text(_ v: Any) -> String {
        var s = v as! String
        for (k, value) in saved {
            if let t = value as? String { s = s.replacingOccurrences(of: "{\(k)}", with: t) }
            else if let l = value as? [String] { s = s.replacingOccurrences(of: "{\(k)}", with: l.first ?? "") }
        }
        return s
    }

    func list(_ v: Any) -> [String] {
        if let s = v as? String, s.hasPrefix("@") { return saved[String(s.dropFirst())] as! [String] }
        return v as! [String]
    }

    func int(_ v: Any) -> Int {
        if let s = v as? String, s.hasPrefix("@") { return saved[String(s.dropFirst())] as! Int }
        return (v as! NSNumber).intValue
    }

    func expect(_ e: [String: Any]) throws {
        let w = where_
        for (key, v) in e {
            switch key {
            case "doc": XCTAssertEqual(proxy.doc, text(v), "\(w): doc")
            case "markedText": XCTAssertEqual(proxy.markedText, text(v), "\(w): markedText")
            case "marked": XCTAssertEqual(proxy.marked, int(v), "\(w): marked")
            case "typed": XCTAssertEqual(composer.typed, text(v), "\(w): typed")
            case "caret": XCTAssertEqual(composer.caret, int(v), "\(w): caret")
            case "selected": XCTAssertEqual(composer.selected, int(v), "\(w): selected")
            case "before": XCTAssertEqual(proxy.before, text(v), "\(w): before")
            case "mode": XCTAssertEqual(composer.mode, text(v), "\(w): mode")
            case "canToggle": XCTAssertEqual(composer.canToggle, (v as! NSNumber).boolValue, "\(w): canToggle")
            case "isComposing": XCTAssertEqual(composer.isComposing, (v as! NSNumber).boolValue, "\(w): isComposing")
            case "engineLoaded": XCTAssertEqual(spy.engine.loaded, (v as! NSNumber).boolValue, "\(w): engineLoaded")
            case "suggestions": XCTAssertEqual(composer.suggestions, list(v), "\(w): suggestions")
            case "notSuggestions": XCTAssertNotEqual(composer.suggestions, list(v), "\(w): suggestions should differ")
            case "suggestionsContain": XCTAssertTrue(composer.suggestions.contains(text(v)), "\(w): \(text(v)) in \(composer.suggestions)")
            case "suggestionsNotContain": XCTAssertFalse(composer.suggestions.contains(text(v)), "\(w): \(text(v)) not in suggestions")
            case "firstSuggestion": XCTAssertEqual(composer.suggestions.first, text(v), "\(w): first Suggestion")
            case "picks": XCTAssertEqual(spy.picks, list(v), "\(w): picks")
            case "picksFile": XCTAssertEqual(picksFile, text(v), "\(w): picks.tsv")
            case "picksFileContains": XCTAssertTrue(picksFile.contains(text(v)), "\(w): picks.tsv has \(text(v))")
            case "suggests": XCTAssertEqual(spy.suggests, int(v), "\(w): suggest calls")
            case "published": XCTAssertEqual(published, int(v), "\(w): published")
            case "fileExists":
                for (f, want) in v as! [String: Any] {
                    XCTAssertEqual(FileManager.default.fileExists(atPath: userDir.appendingPathComponent(f).path),
                                   (want as! NSNumber).boolValue, "\(w): \(f) exists")
                }
            case "file":
                let o = v as! [String: Any]
                XCTAssertEqual(try String(contentsOf: userDir.appendingPathComponent(o["name"] as! String), encoding: .utf8),
                               o["content"] as! String, "\(w): file")
            case "settingsOn":
                for (n, want) in v as! [String: Any] { XCTAssertEqual(settings.isOn(n), (want as! NSNumber).boolValue, "\(w): setting \(n)") }
            case "engineSetting":
                for (n, want) in v as! [String: Any] { XCTAssertEqual(spy.engine.setting(n), (want as! NSNumber).boolValue, "\(w): engine setting \(n)") }
            case "indexOf":
                let o = v as! [String: Any]
                let i = try XCTUnwrap(composer.suggestions.firstIndex(of: o["text"] as! String), "\(w): indexOf")
                if let lt = o["lt"] { XCTAssertLessThan(i, int(lt), "\(w): index") }
                if let gt = o["gt"] { XCTAssertGreaterThan(i, int(gt), "\(w): index") }
                if let eq = o["eq"] { XCTAssertEqual(i, int(eq), "\(w): index") }
            default: XCTFail("\(w): unknown expectation \(key)")
            }
        }
    }
}
