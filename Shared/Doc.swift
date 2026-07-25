import Foundation

enum Config {
    static let appGroup = "group.com.lklyne.scratchy"
    static let key = "doc"
    static let life: TimeInterval = 7 * 24 * 3600
    /// Oldest line still shows at this opacity. Never goes to zero — unreadable text
    /// is a bug, not a feature, and 0.35 stays legible against both backgrounds.
    static let minOpacity = 0.35
}

struct Line: Codable, Hashable {
    var text: String
    var touched: Date
}

struct Doc: Codable, Equatable {
    var lines: [Line] = []
    /// Most recent first.
    var archive: [Line] = []
    var updated: Date = .distantPast
}

extension Line {
    /// 0 = just written, 1 = expired.
    func age(_ now: Date) -> Double {
        min(1, max(0, now.timeIntervalSince(touched) / Config.life))
    }

    func opacity(_ now: Date) -> Double {
        1 - (1 - Config.minOpacity) * age(now)
    }

    var blank: Bool { text.trimmingCharacters(in: .whitespaces).isEmpty }
}

extension Doc {
    /// Text as the editor sees it: one blob.
    var text: String { lines.map(\.text).joined(separator: "\n") }

    /// Fold edited text back into dated lines. A line whose text is unchanged keeps its
    /// clock; anything new or edited starts over. Identity is the content itself —
    /// ponytail: no stable IDs, so retyping a line verbatim reads as "untouched".
    /// Good enough until it isn't; upgrade path is per-line UUIDs threaded through the editor.
    mutating func apply(_ new: String, now: Date = .now) {
        var pool: [String: [Date]] = [:]
        for l in lines { pool[l.text, default: []].append(l.touched) }

        lines = new.components(separatedBy: "\n").map { s in
            if var dates = pool[s], let d = dates.popLast() {
                pool[s] = dates
                return Line(text: s, touched: d)
            }
            return Line(text: s, touched: now)
        }
        updated = now
    }

    /// Move dead lines to the archive. Blank lines just vanish.
    mutating func expire(now: Date = .now) {
        let dead = lines.filter { $0.age(now) >= 1 }
        guard !dead.isEmpty else { return }
        lines.removeAll { $0.age(now) >= 1 }
        archive.insert(contentsOf: dead.filter { !$0.blank }, at: 0)
        updated = now
    }
}

// MARK: - storage

extension Doc {
    private static var defaults: UserDefaults? { UserDefaults(suiteName: Config.appGroup) }

    static func load() -> Doc {
        guard let data = defaults?.data(forKey: Config.key),
              let doc = try? JSONDecoder().decode(Doc.self, from: data)
        else { return Doc() }
        return doc
    }

    /// Local only — cheap enough to call on every keystroke. Feeds the widget.
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Doc.defaults?.set(data, forKey: Config.key)
    }

    /// iCloud round trip. Called on background/foreground, not per keystroke.
    func push() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        NSUbiquitousKeyValueStore.default.set(data, forKey: Config.key)
        NSUbiquitousKeyValueStore.default.synchronize()
    }

    /// Last writer wins, by wall clock. Fine for one person on their own devices.
    static func fromCloud() -> Doc? {
        guard let data = NSUbiquitousKeyValueStore.default.data(forKey: Config.key),
              let doc = try? JSONDecoder().decode(Doc.self, from: data)
        else { return nil }
        return doc
    }
}

// MARK: - self check

#if DEBUG
extension Doc {
    /// ponytail: asserts at launch instead of a test target. Move to XCTest when there's
    /// a second thing worth testing.
    static func selfCheck() {
        let t0 = Date(timeIntervalSince1970: 0)
        var d = Doc(lines: [Line(text: "a", touched: t0), Line(text: "b", touched: t0)])

        d.apply("a\nb changed", now: t0 + 100)
        assert(d.lines[0].touched == t0, "unchanged line kept its clock")
        assert(d.lines[1].touched == t0 + 100, "edited line reset its clock")

        d.apply("a\nb changed\nc", now: t0 + 200)
        assert(d.lines.count == 3 && d.lines[2].touched == t0 + 200, "new line is fresh")

        // duplicates each keep their own date
        var dup = Doc(lines: [Line(text: "x", touched: t0), Line(text: "x", touched: t0 + 50)])
        dup.apply("x\nx", now: t0 + 999)
        assert(Set(dup.lines.map(\.touched)) == [t0, t0 + 50], "duplicate lines keep both clocks")

        var e = Doc(lines: [Line(text: "old", touched: t0), Line(text: "", touched: t0)])
        e.lines.append(Line(text: "new", touched: .now))
        e.expire()
        assert(e.lines.map(\.text) == ["new"], "expired lines left the pad")
        assert(e.archive.map(\.text) == ["old"], "blank lines aren't archived")

        let fresh = Line(text: "f", touched: .now)
        assert(fresh.opacity(.now) > 0.99, "fresh line is opaque")
        assert(abs(Line(text: "o", touched: t0).opacity(t0 + Config.life) - Config.minOpacity) < 0.001,
               "expiring line bottoms out at minOpacity")
    }
}
#endif
