import SwiftUI

/// Bottom overlay showing the current segment as tappable word chips.
struct TranscriptOverlay: View {
    let clip: Clip
    let currentTime: Double
    /// Called with true when the word sheet opens and false when it closes.
    var onSheetChange: ((Bool) -> Void)? = nil
    var showsToggles = true
    /// Shown beside the toggles.
    var note: String?

    @Environment(DeckStore.self) private var deck
    @AppStorage("showPinyin") private var showPinyin = true
    @AppStorage("showEnglish") private var showEnglish = true
    @State private var selection: WordSelection?

    private var segment: Segment? { clip.segment(at: currentTime) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsToggles {
                HStack(spacing: 8) {
                    toggleButton("拼", label: "Pinyin", isOn: $showPinyin)
                    toggleButton("EN", label: "English", isOn: $showEnglish)
                    Spacer()
                    if let note {
                        Text(note).font(Theme.caption.bold()).foregroundStyle(Theme.gold).transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.4), value: note)
            }

            if let segment {
                VStack(alignment: .leading, spacing: 8) {
                    FlowLayout(spacing: 4, lineSpacing: 6) {
                        ForEach(Array(segment.words.enumerated()), id: \.offset) { _, word in
                            wordView(word, in: segment)
                        }
                    }
                    if showEnglish {
                        Text(segment.english)
                            .font(Theme.body)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glass(cornerRadius: 20)
                .environment(\.colorScheme, .dark)
                .shadow(color: .black.opacity(0.4), radius: 8, y: 2)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: segment.id)
            }
        }
        .padding(.horizontal, 14)
        .onChange(of: selection != nil) { _, open in
            onSheetChange?(open)
        }
        .sheet(item: $selection) { sel in
            WordDetailSheet(word: sel.word, segment: sel.segment, clip: clip)
        }
    }

    @ViewBuilder
    private func wordView(_ word: Word, in segment: Segment) -> some View {
        if word.isPunctuation {
            Text(word.hanzi)
                .font(Theme.hanzi(18))
                .foregroundStyle(Theme.textSecondary)
                .padding(.top, showPinyin ? 14 : 0)
        } else {
            let isCurrent = isSpeaking(word)
            let inDeck = deck.contains(word.hanzi)
            Button {
                Haptics.select()
                selection = WordSelection(word: word, segment: segment)
            } label: {
                VStack(spacing: 1) {
                    if showPinyin {
                        if let p = word.pinyin {
                            ToneText(pinyin: p, size: 11)
                        } else {
                            Text(" ").font(.system(size: 11))
                        }
                    }
                    Text(word.hanzi)
                        .font(Theme.hanzi(24))
                        .foregroundStyle(Theme.textPrimary)
                        .overlay(alignment: .bottom) {
                            if inDeck {
                                Capsule()
                                    .fill(Theme.gold)
                                    .frame(height: 2)
                                    .offset(y: 3)
                                    .transition(.opacity)
                            }
                        }
                        .padding(.bottom, inDeck ? 3 : 0)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(.ultraThinMaterial)
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isCurrent ? Theme.accent.opacity(0.55) : Color.white.opacity(0.04))
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isCurrent ? Theme.accent : Theme.stroke, lineWidth: 1)
                    )
                }
                .scaleEffect(isCurrent ? 1.08 : 1.0)
                .shadow(color: isCurrent ? Theme.accent.opacity(0.5) : .black.opacity(0.35),
                        radius: isCurrent ? 8 : 2, y: 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.65), value: isCurrent)
                .animation(.easeInOut(duration: 0.25), value: inDeck)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(word.hanzi), \(word.pinyin ?? ""), \(word.english ?? "")")
        }
    }

    private func isSpeaking(_ word: Word) -> Bool {
        guard let s = word.start, let e = word.end else { return false }
        return currentTime >= s && currentTime < e
    }

    private func toggleButton(_ short: String, label: String, isOn: Binding<Bool>) -> some View {
        Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { isOn.wrappedValue.toggle() }
        } label: {
            Text(short)
                .font(Theme.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundStyle(isOn.wrappedValue ? Color.black : Theme.textPrimary)
                .background(Capsule().fill(isOn.wrappedValue ? Theme.textPrimary : Color.black.opacity(0.45)))
                .overlay(Capsule().stroke(Theme.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label) \(isOn.wrappedValue ? "on" : "off")")
    }
}

private struct WordSelection: Identifiable {
    let id = UUID()
    let word: Word
    let segment: Segment
}

/// Simple wrapping layout: places subviews left-to-right, wrapping to new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 4
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for sv in subviews {
            let size = sv.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                y += lineHeight + lineSpacing
                x = 0; lineHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for sv in subviews {
            let size = sv.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += lineHeight + lineSpacing
                x = bounds.minX; lineHeight = 0
            }
            sv.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
