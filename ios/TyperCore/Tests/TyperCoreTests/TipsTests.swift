import XCTest
@testable import TyperCore

final class TipsTests: XCTestCase {
    func testOrderAndRelevance() {
        let composing = Tip.Context(idle: true, composing: true, suggestions: 3, sing: true)
        let idle = Tip.Context(idle: true, composing: false, suggestions: 0, sing: true)
        XCTAssertEqual(Tip.current(done: [], composing), .pick)
        XCTAssertNil(Tip.current(done: [], idle))  // pick waits for a Phrase; later tips don't jump the queue
        XCTAssertEqual(Tip.current(done: [.pick], composing), .list)
        XCTAssertNil(Tip.current(done: [.pick], Tip.Context(idle: true, composing: true, suggestions: 1, sing: true)))
        XCTAssertEqual(Tip.current(done: [.pick, .list], idle), .layout)
        XCTAssertEqual(Tip.current(done: [.pick, .list, .layout], idle), .mode)
        XCTAssertNil(Tip.current(done: Set(Tip.allCases), idle))
        XCTAssertNil(Tip.current(done: [], Tip.Context(idle: false, composing: true, suggestions: 3, sing: true)))
    }
}
