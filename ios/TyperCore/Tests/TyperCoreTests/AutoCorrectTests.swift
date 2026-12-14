import XCTest

@testable import TyperCore

final class AutoCorrectTests: XCTestCase {
    /// A tiny spell checker: these words are misspelled, with this guess.
    private let guesses = ["teh": "the", "recieve": "receive", "wierd": "weird", "Teh": "The", "zzqx": "quiz", "alot": "a lot"]

    private func fix(_ before: String?, lexicon: [String] = [], rejected: Set<String> = []) -> String? {
        AutoCorrect.correction(before: before, lexicon: lexicon, rejected: rejected) { self.guesses[$0] }
    }

    func testMisspelledWordTakesTheGuess() {
        XCTAssertEqual(fix("I saw teh"), "the")
        XCTAssertEqual(fix("to recieve"), "receive")
        XCTAssertEqual(fix("so wierd"), "weird")
        XCTAssertEqual(fix("alot"), "a lot")
    }

    func testRightOrUnknownWordsStay() {
        XCTAssertNil(fix("hello"))
        XCTAssertNil(fix("zzqx"))  // a guess too far off is not confident
        XCTAssertNil(fix("I saw "))
        XCTAssertNil(fix(""))
        XCTAssertNil(fix(nil))
    }

    func testLoneIAndContractions() {
        XCTAssertEqual(fix("so i"), "I")
        XCTAssertEqual(fix("i"), "I")
        XCTAssertEqual(fix("I dont"), "don't")
        XCTAssertEqual(fix("they cant"), "can't")
        XCTAssertEqual(fix("so im"), "I'm")
        XCTAssertEqual(fix("Dont"), "Don't")  // sentence start
        XCTAssertEqual(fix("ok. Thats"), "That's")
        XCTAssertNil(fix("I'm ill"))
        XCTAssertNil(fix("don't"))
    }

    func testNeverCorrected() {
        XCTAssertNil(fix("met teh", lexicon: ["Teh"]))  // contacts and text replacements
        XCTAssertNil(fix("call teh2"))  // digits
        XCTAssertNil(fix("meet Teh"))  // a capital mid-sentence: a name
        XCTAssertNil(fix("TEH"))
        XCTAssertNil(fix("saw teh", rejected: ["teh"]))  // undone once this session
        XCTAssertNil(fix("so dont", rejected: ["dont"]))
    }

    func testSentenceStartCapitalKeepsCase() {
        XCTAssertEqual(fix("Teh"), "The")
        XCTAssertEqual(fix("Hi. Teh"), "The")
    }

    func testWord() {
        XCTAssertEqual(AutoCorrect.word(before: "hi there"), "there")
        XCTAssertEqual(AutoCorrect.word(before: "it's"), "it's")
        XCTAssertEqual(AutoCorrect.word(before: "hi, "), "")
    }

    func testPeriodShortcut() {
        XCTAssertTrue(AutoCorrect.periodShortcut(before: "hello "))
        XCTAssertTrue(AutoCorrect.periodShortcut(before: "at 5 "))
        XCTAssertFalse(AutoCorrect.periodShortcut(before: "hello"))
        XCTAssertFalse(AutoCorrect.periodShortcut(before: "hello.  "))
        XCTAssertFalse(AutoCorrect.periodShortcut(before: "hello. "))
        XCTAssertFalse(AutoCorrect.periodShortcut(before: " "))
        XCTAssertFalse(AutoCorrect.periodShortcut(before: nil))
    }

    func testDistance() {
        XCTAssertEqual(AutoCorrect.distance("teh", "the"), 1)
        XCTAssertEqual(AutoCorrect.distance("abc", "abc"), 0)
        XCTAssertEqual(AutoCorrect.distance("", "ab"), 2)
        XCTAssertEqual(AutoCorrect.distance("kitten", "sitting"), 3)
    }
}
