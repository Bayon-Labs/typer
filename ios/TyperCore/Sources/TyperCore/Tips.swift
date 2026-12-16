import Foundation

/// One-time coach marks in the keyboard, shown in this order, each until its action is done.
public enum Tip: String, CaseIterable {
    case pick, list, layout, mode  // the main features only

    /// What the keyboard shows right now; `idle` means plain letter keys: no panel, search or Clipboard open.
    public struct Context {
        public var idle: Bool, composing: Bool, suggestions: Int, sing: Bool
        public init(idle: Bool, composing: Bool, suggestions: Int, sing: Bool) {
            self.idle = idle; self.composing = composing; self.suggestions = suggestions; self.sing = sing
        }
    }

    /// The first Tip not done, if it fits the moment; never a later one while an earlier waits, so they come one at a time.
    public static func current(done: Set<Tip>, _ c: Context) -> Tip? {
        guard c.idle, let next = allCases.first(where: { !done.contains($0) }) else { return nil }
        let fits: Bool
        switch next {
        case .pick: fits = c.composing && c.suggestions > 0
        case .list: fits = c.composing && c.suggestions > 1
        case .layout, .mode: fits = !c.composing && c.sing  // the កខគ and ខ keys live on the Sing layout
        }
        return fits ? next : nil
    }

    public func text(khmer: Bool) -> String {
        switch self {
        case .pick: return khmer ? "ចុចពាក្យដែលបានណែនាំ ដើម្បីដាក់ជាខ្មែរ" : "Tap the suggestion to put it in Khmer"
        case .list: return khmer ? "ចុចលេខ ដើម្បីមើលពាក្យផ្សេងទៀត" : "Tap the number to see more choices"
        case .layout: return khmer ? "ចុច កខគ ដើម្បីវាយអក្សរខ្មែរផ្ទាល់" : "Tap កខគ to type Khmer letters directly"
        case .mode: return khmer ? "ចុច ខ ដើម្បីវាយអង់គ្លេស" : "Tap ខ to type English"
        }
    }

    /// Done flags live in the extension's own defaults ("tip.pick", ...): no Full Access needed.
    public static func loadDone(_ d: UserDefaults = .standard) -> Set<Tip> { Set(allCases.filter { d.bool(forKey: "tip.\($0.rawValue)") }) }
    public func markDone(_ d: UserDefaults = .standard) { d.set(true, forKey: "tip.\(rawValue)") }
}
