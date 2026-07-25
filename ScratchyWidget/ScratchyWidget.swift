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

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            let lines = entry.doc.lines.filter { !$0.blank }
            if lines.isEmpty {
                Text("scratch").foregroundStyle(.tertiary)
            } else {
                ForEach(lines.suffix(8), id: \.self) { line in
                    Text(line.text)
                        .lineLimit(1)
                        .opacity(flatten ? 1 : line.opacity(entry.date))
                }
            }
            Spacer(minLength: 0)
        }
        .font(.system(.caption, design: .monospaced))
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "scratchy://edit"))
    }
}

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
