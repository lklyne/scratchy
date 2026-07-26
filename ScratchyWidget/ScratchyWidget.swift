import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    let doc: Doc
}

struct Provider: TimelineProvider {
    func placeholder(in _: Context) -> Entry {
        Entry(date: .now, doc: Doc(lines: [
            Line(text: "415-555-0182 dana", touched: .now),
            Line(text: "tire psi 34 front", touched: .now.addingTimeInterval(-3 * 86400)),
            Line(text: "oat milk", touched: .now.addingTimeInterval(-6 * 86400)),
        ]))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : Entry(date: .now, doc: Doc.load()))
    }

    func getTimeline(in _: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        // Fade moves over days, so hourly is plenty. The app also nudges us on background.
        let now = Date.now
        completion(Timeline(entries: [Entry(date: now, doc: Doc.load())],
                            policy: .after(now.addingTimeInterval(3600))))
    }
}

struct ScratchyWidgetView: View {
    var entry: Entry
    @Environment(\.accessibilityReduceTransparency) private var flatten

    /// SwiftUI has no paragraph-spacing modifier (`.lineSpacing` only pads *wrapped* lines
    /// inside one Text, and Text ignores NSParagraphStyle). Each line is its own Text, so
    /// the stack's spacing is the leading and a blank line becomes an explicit gap.
    private static let leading = 2.0
    private static let paragraphGap = 6.0
    private static let maxLines = 12

    var body: some View {
        VStack(alignment: .leading, spacing: Self.leading) {
            // ponytail: blanks stay as gaps, so paragraphs read the way they were typed.
            // Leading/trailing blanks are just slack from the editor — drop those.
            let lines = Array(entry.doc.lines.drop { $0.blank }.reversed().drop { $0.blank }.reversed())
            if lines.isEmpty {
                Text("scratch").foregroundStyle(.tertiary)
            } else {
                ForEach(Array(lines.suffix(Self.maxLines).enumerated()), id: \.offset) { _, line in
                    if line.blank {
                        Color.clear.frame(height: Self.paragraphGap)
                    } else {
                        // wraps, same as the editor
                        Text(line.text)
                            .opacity(flatten ? 1 : line.opacity(entry.date))
                    }
                }
            }
            // ponytail: wrapped lines make the height unpredictable, so an overfull pad
            // clips its newest lines off the bottom. Fix by measuring with a GeometryReader
            // if it bites; suffix(maxLines) keeps it rare.
            Spacer(minLength: 0)
        }
        .font(Config.widgetFont)
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "scratchy://edit"))
    }
}

#if DEBUG
/// Lines as (text, days old). "" is a paragraph break.
private func sample(_ pairs: [(String, Double)]) -> Entry {
    Entry(date: .now, doc: Doc(lines: pairs.map {
        Line(text: $0.0, touched: .now.addingTimeInterval(-$0.1 * 86400))
    }))
}

#Preview("short", as: .systemSmall) { ScratchyWidget() } timeline: {
    sample([("oat milk", 0), ("eggs", 0.2), ("", 0), ("tire psi 34", 3)])
}

#Preview("paragraphs", as: .systemMedium) { ScratchyWidget() } timeline: {
    sample([
        ("415-555-0182 dana", 0),
        ("", 0),
        ("tire psi 34 front", 3),
        ("36 rear", 3),
        ("", 0),
        ("oat milk", 6.9),
    ])
}

#Preview("long + stale", as: .systemLarge) { ScratchyWidget() } timeline: {
    // a break every 3rd line, so the paragraph gap shows against the fade ramp
    sample({
        var out: [(String, Double)] = []
        for i in 0 ..< 14 {
            out.append(("line \(i) — a fairly long one that will clip", Double(i) / 2))
            if i % 3 == 2 { out.append(("", 0)) }
        }
        return out
    }())
}

#Preview("empty", as: .systemSmall) { ScratchyWidget() } timeline: { sample([]) }
#endif

@main
struct ScratchyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ScratchyWidget", provider: Provider()) { entry in
            ScratchyWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Scratchy")
        .description("Your scratchpad, fading.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
