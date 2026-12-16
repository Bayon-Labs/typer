import Foundation

/// "Enjoying Typer?", asked once in the app after the Keyboard has been used on a few different days.
/// The Keyboard counts the days in the shared App Group defaults; the app reads them and asks.
public enum RatePrompt {
    public static let group = "group.com.bayonlabs.typer"
    public static let minDays = 5

    /// Ask only once, whatever the answer was, and only after `minDays` days of typing.
    public static func shouldAsk(days: Int, asked: Bool) -> Bool { !asked && days >= minDays }

    /// Counts `now`'s day once, however often the Keyboard opens that day.
    public static func noteUse(_ d: UserDefaults?, now: Date = Date()) {
        guard let d else { return }
        let day = Calendar.current.dateComponents([.year, .month, .day], from: now)
        let key = "\(day.year!)-\(day.month!)-\(day.day!)"
        guard d.string(forKey: "rate.lastDay") != key else { return }
        d.set(key, forKey: "rate.lastDay")
        d.set(d.integer(forKey: "rate.days") + 1, forKey: "rate.days")
    }

    public static func shouldAsk(_ d: UserDefaults?) -> Bool {
        guard let d else { return false }
        return shouldAsk(days: d.integer(forKey: "rate.days"), asked: d.bool(forKey: "rate.asked"))
    }

    public static func markAsked(_ d: UserDefaults?) { d?.set(true, forKey: "rate.asked") }
}
