import XCTest
@testable import TyperCore

final class RatePromptTests: XCTestCase {
    func testAsksOnceAfterFiveDays() {
        let d = UserDefaults(suiteName: "RatePromptTests")!
        d.removePersistentDomain(forName: "RatePromptTests")
        let day: TimeInterval = 86_400
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        RatePrompt.noteUse(d, now: start)
        RatePrompt.noteUse(d, now: start.addingTimeInterval(60))  // same day counts once
        XCTAssertEqual(d.integer(forKey: "rate.days"), 1)
        for i in 1..<4 { RatePrompt.noteUse(d, now: start.addingTimeInterval(Double(i) * day)) }
        XCTAssertFalse(RatePrompt.shouldAsk(d))  // 4 days
        RatePrompt.noteUse(d, now: start.addingTimeInterval(4 * day))
        XCTAssertTrue(RatePrompt.shouldAsk(d))
        RatePrompt.markAsked(d)
        RatePrompt.noteUse(d, now: start.addingTimeInterval(9 * day))
        XCTAssertFalse(RatePrompt.shouldAsk(d))  // never again
    }
}
