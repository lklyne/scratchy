import SwiftUI

struct ContentView: View {
    @State private var store = Store()
    @State private var attr = AttributedString()
    @State private var plain = ""
    @State private var selection = AttributedTextSelection()
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceTransparency) private var flatten

    var body: some View {
        // ponytail: archive lives below the pad, so the natural scroll top IS the pad.
        // Putting it above needs the scroll pinned past it, and neither scrollTo nor
        // scrollPosition lands correctly once the keyboard resizes the viewport.
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TextEditor(text: $attr, selection: $selection)
                    .scrollDisabled(true)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    // ponytail: editor claims a screen's worth so the archive starts
                    // offscreen below. Swap for a measured height if it feels short.
                    .containerRelativeFrame(.vertical)
                archive
            }
            .padding(.horizontal)
            .padding(.top, Self.topPad)
        }
        .font(Config.font)
        .overlay(alignment: .topLeading) { placeholder }
        .overlay(alignment: .topTrailing) { age }
        .onAppear {
            restyle()
            focused = true
        }
        .onChange(of: attr) { _, new in
            let text = String(new.characters)
            guard text != plain else { return } // our own restyle, not a keystroke
            plain = text
            store.edit(text)
            restyle()
        }
        .onChange(of: phase) { _, new in
            if new == .active {
                store.pull()
                restyle()
            } else {
                store.flush()
            }
        }
    }

    /// macOS draws under the title bar, so the pad needs its own breathing room; iOS doesn't.
    #if os(macOS)
    private static let topPad = 12.0
    #else
    private static let topPad = 0.0
    #endif

    /// Where the editor actually draws its first glyph: the VStack's padding plus the text
    /// view's own insets. UITextView pads 8 at the top; NSTextView pads nothing.
    #if os(macOS)
    private static let firstGlyph = (x: 21.0, y: topPad)
    #else
    private static let firstGlyph = (x: 21.0, y: topPad + 8)
    #endif

    @ViewBuilder private var placeholder: some View {
        if store.doc.lines.allSatisfy(\.blank) && store.doc.archive.isEmpty {
            Text("scratch")
                .font(Config.font)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, Self.firstGlyph.x)
                .padding(.top, Self.firstGlyph.y)
                .allowsHitTesting(false)
        }
    }

    /// Age of the oldest line the cursor or selection touches. ponytail: parked top-right
    /// rather than beside the line — SwiftUI won't hand out a caret rect. Upgrade path is
    /// a UIViewRepresentable/NSViewRepresentable text view exposing firstRect(for:).
    @ViewBuilder private var age: some View {
        if let touched = selectedTouch {
            Text(touched.ageLabel())
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, Self.firstGlyph.x)
                .padding(.top, Self.firstGlyph.y)
                .allowsHitTesting(false)
        }
    }

    private var selectedTouch: Date? {
        func offset(_ i: AttributedString.Index) -> Int {
            attr.characters.distance(from: attr.startIndex, to: i)
        }
        let picked: [Range<Int>]
        switch selection.indices(in: attr) {
        case .insertionPoint(let i): picked = [offset(i) ..< offset(i)]
        case .ranges(let set): picked = set.ranges.map { offset($0.lowerBound) ..< offset($0.upperBound) }
        }
        return store.doc.oldestTouch(in: picked)
    }

    @ViewBuilder private var archive: some View {
        if !store.doc.archive.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Divider().padding(.bottom, 8)
                ForEach(store.doc.archive.indices, id: \.self) { i in
                    Text(store.doc.archive[i].text)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Repaint every line at its current age. Text is untouched; only color moves.
    private func restyle() {
        let now = Date.now
        var out = AttributedString()
        for (i, line) in store.doc.lines.enumerated() {
            var piece = AttributedString(i == 0 ? line.text : "\n" + line.text)
            piece.foregroundColor = .primary.opacity(flatten ? 1 : line.opacity(now))
            out += piece
        }
        plain = String(out.characters)
        attr = out
    }
}
