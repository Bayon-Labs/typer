import CoreGraphics
import Foundation

public enum KeyPage: Int { case letters, numbers, symbols }

public enum KeyAction: Hashable {
    case char(String), punct(String)
    case shift, symbols, page, emoji, clipboard, backspace, globe, mode, space, returnKey
    case slot  // the idle bar's rightmost slot: switch layouts
}

public struct Key: Equatable {
    public let action: KeyAction
    public let rect: CGRect
    /// Long-press list (Khmer layout letters only); empty: no long-press.
    public let longPress: [String]
    public init(action: KeyAction, rect: CGRect, longPress: [String] = []) {
        self.action = action; self.rect = rect; self.longPress = longPress
    }
}

/// Key frames in the keyboard view's coordinates. The SwiftUI keys are drawn from these and the UIKit touch layer
/// hit-tests against them, so what you see is what you hit.
public enum KeyLayout {
    public static let margin: CGFloat = 6  // same side inset for bar and keys; clears the iOS 26 frame's rounded corners
    public static let gap: CGFloat = 6
    public static let keyHeight: CGFloat = 43
    public static let rowGap: CGFloat = 8
    public static let barTop: CGFloat = 10
    public static let barHeight: CGFloat = 40
    public static let rowsTop: CGFloat = barTop + barHeight + 6
    /// Candidate bar + gap + four rows: the controller sizes the keyboard to exactly this.
    public static let height: CGFloat = rowsTop + 4 * keyHeight + 3 * rowGap + 4
    /// The Khmer layout's letters, and the letters with the number row: one row more.
    public static let khmerHeight: CGFloat = height + keyHeight + rowGap
    public static let slotWidth: CGFloat = 52

    private static let letters = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private static let numbers = ["1234567890", "-/:;()$&@\"", ".,?!'"]
    private static let symbols = ["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"]
    /// The idle candidate bar's keys: Khmer punctuation in Khmer mode, the 123-page regulars in English mode.
    public static let punctuation = ["។", "៕", "ៗ", "៛", "?", "!"]
    public static let englishPunctuation = [",", ".", "'", "\"", "@", "-"]
    public static let khmerPunctuation = punctuation + [",", "."]

    /// `bar`: the idle candidate bar's punctuation keys, then the slot; empty while composing. `upper`: letters page
    /// with shift on (the Khmer layout: its shift layer). `khmer`: the Khmer layout, 4 rows of 12 letters and no ខ/EN key.
    /// `clipboard`: the Clipboard button just left of the slot on the idle bar (the caller hides it without Full Access and in password fields).
    /// `numberRow`: 1–0 in a row of their own above the Sing letters (the Khmer layout has its digits already); without
    /// it, q–p hold them on a long press instead.
    public static func keys(width w: CGFloat, page: KeyPage, upper: Bool, globe: Bool, bar: [String],
                            khmer: Bool = false, clipboard: Bool = false, numberRow: Bool = false) -> [Key] {
        let inner = w - 2 * margin
        let kw = (inner - 9 * gap) / 10
        let fw = (inner - 7 * kw - 8 * gap) / 2  // function key beside the letters of row 3
        var out: [Key] = []
        func add(_ a: KeyAction, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat = keyHeight,
                 longPress: [String] = []) {
            out.append(Key(action: a, rect: CGRect(x: x, y: y, width: width, height: height), longPress: longPress))
        }

        // the Clipboard button sits just left of the slot, so the idle bar ends in two buttons as the composing bar does
        let slotX = w - margin - slotWidth, clipX = slotX - gap - slotWidth
        let tail = clipboard ? slotWidth + gap : 0  // room the Clipboard button takes before the slot
        if !bar.isEmpty {
            let n = CGFloat(bar.count)
            let pw = (inner - slotWidth - tail - n * gap) / n
            for (j, p) in bar.enumerated() { add(.punct(p), margin + CGFloat(j) * (pw + gap), barTop + 2, pw, 36) }
        }
        if !bar.isEmpty {
            if clipboard { add(.clipboard, clipX, barTop + 2, slotWidth, 36) }
            add(.slot, slotX, barTop + 2, slotWidth, 36)
        }

        let khmerLetters = khmer && page == .letters
        if khmerLetters {
            let kw = (inner - 11 * gap) / 12
            for (i, row) in (upper ? KhmerKeys.shift : KhmerKeys.base).enumerated() {
                let y = rowsTop + CGFloat(i) * (keyHeight + rowGap)
                var x = margin
                if i == 3 { add(.shift, x, y, kw); x += kw + gap }
                for s in row { add(.char(s), x, y, kw, longPress: KhmerKeys.longPress[s] ?? []); x += kw + gap }
                if i == 3 { add(.backspace, x, y, kw) }
            }
        }

        let digits = numberRow && page == .letters && !khmerLetters
        if digits {
            for (j, c) in numbers[0].enumerated() { add(.char(String(c)), margin + CGFloat(j) * (kw + gap), rowsTop, kw) }
        }

        let rows = [letters, numbers, symbols][page.rawValue]
        for i in 0..<3 where !khmerLetters {
            let y = rowsTop + CGFloat(i + (digits ? 1 : 0)) * (keyHeight + rowGap)
            let chars = Array(rows[i])
            var x = margin
            if i == 2 {
                add(page == .letters ? .shift : .symbols, x, y, fw)
                x += fw + gap
            }
            if i == 1 && page == .letters { x += (kw + gap) / 2 }
            let cw = i == 2 && page != .letters ? (inner - 2 * fw - 6 * gap) / 5 : kw
            for (j, c) in chars.enumerated() {
                let s = String(c)
                let digit = page == .letters && i == 0 && !digits ? [String(Array(numbers[0])[j])] : []
                add(.char(page == .letters && upper ? s.uppercased() : s), x, y, cw, longPress: digit)
                x += cw + gap
            }
            if i == 2 { add(.backspace, x, y, fw) }
        }

        let y = rowsTop + (khmerLetters || digits ? 4 : 3) * (keyHeight + rowGap)
        var x = margin
        func fixed(_ a: KeyAction, _ f: CGFloat) { add(a, x, y, kw * f); x += kw * f + gap }
        fixed(.page, 1.35)
        fixed(.emoji, 1.1)
        if globe { fixed(.globe, 1.1) }
        if !khmer { fixed(.mode, 1.1) }
        let space = w - margin - kw * 2.1 - x - gap  // flexible
        add(.space, x, y, space)
        add(.returnKey, x + space + gap, y, kw * 2.1)
        return out
    }

    /// `keys` in a view only `height` tall: iOS doesn't always give the keyboard the height it asked for (it keeps the
    /// old one after a Khmer/Latin switch, or drops a change made mid-resize). The key rows (below the bar) then shrink
    /// toward their top so the bottom row, with space, stays inside; the bar keys stay put. Fits already: unchanged.
    public static func fit(_ keys: [Key], height: CGFloat) -> [Key] {
        let rows = keys.filter { $0.rect.minY >= rowsTop }
        guard let top = rows.map(\.rect.minY).min(), let bottom = rows.map(\.rect.maxY).max(), bottom + 4 > height else { return keys }
        let s = max(0, height - 4 - top) / (bottom - top)
        return keys.map { k in
            guard k.rect.minY >= rowsTop else { return k }
            let r = CGRect(x: k.rect.minX, y: top + (k.rect.minY - top) * s, width: k.rect.width, height: k.rect.height * s)
            return Key(action: k.action, rect: r, longPress: k.longPress)
        }
    }

    /// The key containing the point, else the nearest by distance to its rect: no dead zones in gaps or at the edges.
    public static func hit(_ p: CGPoint, in keys: [Key]) -> Key? {
        func dist(_ r: CGRect) -> CGFloat {
            hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY))
        }
        return keys.min { dist($0.rect) < dist($1.rect) }
    }

    /// `hit`, but a letter touch near its key's edge goes to a likelier neighbouring letter, like Apple's keyboard
    /// growing the likely next letters. `likely`: lowercased letter -> weight, empty for no bias. The key's middle
    /// (inset `edge` of its size each side) always gets the key; a neighbour counts if within `edge` of its size plus a gap.
    public static func hit(_ p: CGPoint, in keys: [Key], likely: [String: Double], edge: CGFloat = 0.3) -> Key? {
        guard let k = hit(p, in: keys) else { return nil }
        func weight(_ k: Key) -> Double? { if case .char(let c) = k.action { likely[c.lowercased()] ?? 0 } else { nil } }
        let r = k.rect, ex = r.width * edge, ey = r.height * edge
        guard !likely.isEmpty, let own = weight(k), !r.insetBy(dx: ex, dy: ey).contains(p) else { return k }
        let near = keys.filter { n in
            let dx = max(n.rect.minX - p.x, 0, p.x - n.rect.maxX), dy = max(n.rect.minY - p.y, 0, p.y - n.rect.maxY)
            return dx <= ex + gap && dy <= ey + rowGap
        }
        let best = near.compactMap { n in weight(n).map { (n, $0) } }.max { $0.1 < $1.1 }
        return best.map { $0.1 > own ? $0.0 : k } ?? k
    }
}

/// A held key's long-press panel: the key's own text then its list, one cell each, in a row above the key. Cell 0
/// sits over the key and the list runs toward the keyboard's wider half (leftward near the right edge, like Gboard);
/// the row is then shifted inside the keyboard if it overhangs.
public struct LongPressPanel: Equatable {
    public static let cellHeight: CGFloat = 48
    public let options: [String]
    /// `cells[i]` shows `options[i]`.
    public let cells: [CGRect]
    /// The option picked when the finger lets go without sliding: a top-row letter's digit (as on Gboard), else the key's own text.
    public var start: Int { options.count == 2 && options[1].count == 1 && options[1].first!.isASCII && options[1].first!.isNumber ? 1 : 0 }

    public init(key: Key, width: CGFloat) {
        let own: [String] = if case .char(let t) = key.action { [t] } else { [] }
        self.init(options: own + key.longPress, above: key.rect, width: width)
    }

    /// The same panel above any rect, e.g. an emoji in the Emoji panel (its skin tones).
    public init(options: [String], above r: CGRect, width: CGFloat) {
        self.options = options
        let cw = r.width + 8
        let step = r.midX < width / 2 ? cw : -cw
        let y = max(0, r.minY - Self.cellHeight - 4)
        let xs = options.indices.map { r.midX - cw / 2 + CGFloat($0) * step }
        let lo = xs.min()!, hi = xs.max()! + cw, m = KeyLayout.margin
        let dx = lo < m ? m - lo : hi > width - m ? width - m - hi : 0
        cells = xs.map { CGRect(x: $0 + dx, y: y, width: cw, height: Self.cellHeight) }
    }

    /// The option under a finger at `x`; past either end, the end cell.
    public func index(at x: CGFloat) -> Int {
        cells.indices.min { abs(cells[$0].midX - x) < abs(cells[$1].midX - x) }!
    }
}

public enum KeyEffect: Equatable {
    case press  // touch-down feedback: haptic and click
    case fire(KeyAction)
    case startRepeat, stopRepeat  // backspace auto-repeat (0.4 s, then every 0.08 s); the caller owns the timer
}

/// Touch semantics like Apple's keyboard. Keys fire on touch-up for the key under the finger; a new touch finishes
/// every earlier one at once (rollover), so at most one touch is live. Backspace fires on touch-down and repeats.
public struct KeyTouches<ID: Hashable> {
    private var held: (id: ID, key: Key, repeating: Bool)?
    public init() {}

    /// The key(s) to highlight.
    public var pressed: [Key] { held.map { [$0.key] } ?? [] }

    public mutating func down(_ id: ID, _ key: Key) -> [KeyEffect] {
        var fx: [KeyEffect] = []
        if let h = held { fx.append(h.repeating ? .stopRepeat : .fire(h.key.action)) }
        fx.append(.press)
        held = (id, key, key.action == .backspace)
        if key.action == .backspace { fx += [.fire(.backspace), .startRepeat] }
        return fx
    }

    public mutating func move(_ id: ID, _ key: Key) -> [KeyEffect] {
        guard let h = held, h.id == id, h.key != key else { return [] }
        held = (id, key, false)
        return h.repeating ? [.stopRepeat] : []
    }

    public mutating func up(_ id: ID, _ key: Key) -> [KeyEffect] {
        guard let h = held, h.id == id else { return [] }
        held = nil
        return h.repeating ? [.stopRepeat] : [.fire(key.action)]
    }

    public mutating func cancel(_ id: ID) -> [KeyEffect] {
        guard let h = held, h.id == id else { return [] }
        held = nil
        return h.repeating ? [.stopRepeat] : []
    }
}

/// The space-bar trackpad (hold space while not composing): the finger moves the caret freely, like Apple's keyboard.
/// `move(to:)` turns finger travel into whole clusters (horizontal) and lines (vertical), carrying the remainder.
/// Faster horizontal travel moves more clusters per pt, up to 2x.
public struct Trackpad {
    public static let stepX: CGFloat = 7    // pt per cluster
    public static let stepY: CGFloat = 22   // pt per line
    public static let holdTime = 0.35       // s on space before the trackpad starts
    private var last: CGPoint
    private var remX: CGFloat = 0
    private var remY: CGFloat = 0
    public init(at p: CGPoint) { last = p }

    /// `dt` is the seconds since the last move; 0 = no acceleration.
    public mutating func move(to p: CGPoint, dt: TimeInterval = 0) -> (dx: Int, dy: Int) {
        let mx = p.x - last.x
        let speed = dt > 0 ? abs(mx) / CGFloat(dt) : 0  // pt/s: 150 and under is a crawl, 750 and over is 2x
        let gain = 1 + min(1, max(0, (speed - 150) / 600))
        remX += mx * gain / Self.stepX
        remY += (p.y - last.y) / Self.stepY
        last = p
        let dx = Int(remX.rounded(.towardZero)), dy = Int(remY.rounded(.towardZero))
        remX -= CGFloat(dx); remY -= CGFloat(dy)
        return (dx, dy)
    }
}
