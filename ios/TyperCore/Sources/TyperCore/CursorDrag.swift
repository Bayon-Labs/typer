import Foundation

/// The UTF-16 offset for `adjustTextPosition(byCharacterOffset:)` that moves the caret `clusters`
/// clusters (negative = left, positive = right) without stopping inside one. Clamped to the
/// available context; 0 when the context is nil or empty in that direction.
/// A cluster is a Swift `Character`, except that a coeng (U+17D2) joins the next one: the runtime's
/// grapheme rules split ខ្ញុំ into ខ្ + ញុំ, which is exactly the break the drag must not stop at.
public func cursorOffset(before: String?, after: String?, clusters: Int) -> Int {
    func units(_ s: String?) -> [Int] {  // UTF-16 length of each cluster
        var out: [Int] = []
        var joined = false
        for ch in s ?? "" {
            if joined { out[out.count - 1] += ch.utf16.count } else { out.append(ch.utf16.count) }
            joined = ch.unicodeScalars.last?.value == 0x17D2
        }
        return out
    }
    return clusters < 0
        ? -units(before).suffix(-clusters).reduce(0, +)
        : units(after).prefix(clusters).reduce(0, +)
}

/// The UTF-16 offset that moves the caret `lines` lines (negative = up) to the same column.
/// A keyboard sees only text, not how the app wraps it, so a hard line is taken to wrap every `wrap` clusters
/// (the caller's estimate of one visual line); hard newlines are exact. Up stops at the start of `before`,
/// down at the end of `after`. Columns are counted in clusters, so a move never lands inside one.
public func lineOffset(before: String?, after: String?, lines: Int, wrap: Int = .max) -> Int {
    let b = clusterTexts(before), a = clusterTexts(after), text = b + a, w = max(wrap, 1)
    let nl = text.indices.filter { text[$0] == "\n" }  // newline clusters
    func lineStart(_ p: Int) -> Int { (nl.last { $0 < p } ?? -1) + 1 }
    func lineEnd(_ p: Int) -> Int { nl.first { $0 >= p } ?? text.count }
    var pos = b.count
    for _ in 0..<abs(lines) {
        let s = lineStart(pos), e = lineEnd(pos), o = pos - s, col = o % w
        if lines < 0 {
            if o >= w { pos -= w; continue }  // the row above, same hard line
            if s == 0 { pos = 0; break }
            let ps = lineStart(s - 1), len = s - 1 - ps
            pos = ps + min(len / w * w + col, len)  // last row of the line above
        } else {
            if (o / w + 1) * w <= e - s { pos = s + min(o + w, e - s); continue }  // the row below, same hard line
            if e == text.count { pos = text.count; break }
            let ns = e + 1, len = lineEnd(ns) - ns
            pos = ns + min(col, len)  // first row of the line below
        }
    }
    let d = pos - b.count
    return d < 0 ? -b.suffix(-d).reduce(0) { $0 + $1.utf16.count } : a.prefix(d).reduce(0) { $0 + $1.utf16.count }
}

/// Clusters as `cursorOffset` counts them: Characters, with a coeng joined to the next one.
private func clusterTexts(_ s: String?) -> [String] {
    var out: [String] = [], joined = false
    for ch in s ?? "" {
        if joined { out[out.count - 1].append(ch) } else { out.append(String(ch)) }
        joined = ch.unicodeScalars.last?.value == 0x17D2
    }
    return out
}
