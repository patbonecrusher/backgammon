import BackgammonCore

/// Standard backgammon notation for a play, for example "13/7 8/7" or "bar/20* 6/off".
enum Notation {
    static func describe(_ steps: [Step]) -> String {
        guard !steps.isEmpty else { return String(localized: "No move") }
        func name(_ lane: Int) -> String { lane == Board.bar ? String(localized: "bar") : lane == Step.off ? String(localized: "off") : "\(lane + 1)" }
        // Count repeats so that two checkers making the same move read "13/7(2)".
        var parts: [(text: String, count: Int)] = []
        for step in steps {
            let text = "\(name(step.from))/\(name(step.to))\(step.hit ? "*" : "")"
            if let index = parts.firstIndex(where: { $0.text == text }) { parts[index].count += 1 } else { parts.append((text, 1)) }
        }
        return parts.map { $0.count > 1 ? "\($0.text)(\($0.count))" : $0.text }.joined(separator: "  ")
    }
}
