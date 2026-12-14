/// English mode's autocorrect on space or punctuation, like Apple's keyboard. Pure: the spell checker is a closure.
public enum AutoCorrect {
    /// Typed without the apostrophe; "ill", "id", "were", "well" are words, so they stay.
    static let contractions: [String: String] = [
        "im": "I'm", "ive": "I've", "dont": "don't", "cant": "can't", "wont": "won't", "isnt": "isn't",
        "arent": "aren't", "wasnt": "wasn't", "werent": "weren't", "didnt": "didn't", "doesnt": "doesn't",
        "hasnt": "hasn't", "havent": "haven't", "hadnt": "hadn't", "couldnt": "couldn't", "shouldnt": "shouldn't",
        "wouldnt": "wouldn't", "mustnt": "mustn't", "thats": "that's", "whats": "what's", "theres": "there's",
        "youre": "you're", "theyre": "they're", "youve": "you've", "theyve": "they've", "weve": "we've",
        "youll": "you'll", "theyll": "they'll", "itll": "it'll", "lets": "let's", "aint": "ain't",
    ]

    /// The word right before the caret: letters, apostrophes and digits (a word with digits is never corrected).
    public static func word(before: String?) -> String {
        String((before ?? "").reversed().prefix { $0.isLetter || $0.isNumber || $0 == "'" }.reversed())
    }

    /// What the word before the caret becomes when a space or punctuation is typed; nil leaves it.
    /// `guess` is the spell checker: nil if the word is spelled right, else its best guess (nil if none).
    /// `rejected`: lowercased words the user undid a correction of.
    public static func correction(before: String?, lexicon: [String], rejected: Set<String>,
                                  guess: (String) -> String?) -> String? {
        let w = word(before: before)
        let lower = w.lowercased()
        guard !w.isEmpty, !w.contains(where: \.isNumber), !rejected.contains(lower),
              !lexicon.contains(where: { $0.lowercased() == lower }) else { return nil }
        let capital = w.first!.isUppercase
        if capital {  // a capital mid-sentence is a name; at a sentence start only a lone capital (not "USA")
            let start = AutoCap.shouldShift(before: String((before ?? "").dropLast(w.count)), kind: .sentences, khmerMode: false)
            guard start, w.dropFirst().allSatisfy({ !$0.isUppercase }) else { return nil }
        }
        if w == "i" { return "I" }
        if let c = contractions[lower] { return capital ? c.prefix(1).uppercased() + c.dropFirst() : c }
        guard w.count > 1, let g = guess(w), g.lowercased() != lower, distance(lower, g.lowercased()) <= 2 else { return nil }
        return capital ? g.prefix(1).uppercased() + g.dropFirst() : g
    }

    /// Double space after a word types ". " instead ("." shortcut): the text ends in a letter or digit, then one space.
    public static func periodShortcut(before: String?) -> Bool {
        let t = Array((before ?? "").suffix(2))
        return t.count == 2 && t[1] == " " && (t[0].isLetter || t[0].isNumber)
    }

    /// Edits (insert, delete, change, swap two neighbours) from `a` to `b`; a guess further off is not confident enough.
    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var d = (0...a.count).map { i in (0...b.count).map { j in i == 0 ? j : j == 0 ? i : 0 } }
        for i in a.indices.map({ $0 + 1 }) {
            for j in b.indices.map({ $0 + 1 }) {
                d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1) }
            }
        }
        return d[a.count][b.count]
    }
}
