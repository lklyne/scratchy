import SwiftUI

struct ContentView: View {
    @State private var store = Store()
    @State private var attr = AttributedString()
    @State private var plain = ""
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceTransparency) private var flatten

    var body: some View {
        // ponytail: archive lives below the pad, so the natural scroll top IS the pad.
        // Putting it above needs the scroll pinned past it, and neither scrollTo nor
        // scrollPosition lands correctly once the keyboard resizes the viewport.
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                TextEditor(text: $attr)
                    .scrollDisabled(true)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    // ponytail: editor claims a screen's worth so the archive starts
                    // offscreen below. Swap for a measured height if it feels short.
                    .containerRelativeFrame(.vertical)
                archive
            }
            .padding(.horizontal)
        }
        .font(.system(.body, design: .monospaced))
        .overlay(alignment: .topLeading) { placeholder }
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

    @ViewBuilder private var placeholder: some View {
        if store.doc.lines.allSatisfy(\.blank) && store.doc.archive.isEmpty {
            Text("scratch")
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 21)
                .padding(.top, 8)
                .allowsHitTesting(false)
        }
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
