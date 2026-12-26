import SwiftUI

/// Pinyin & tones primer plus a listening quiz.
struct TonesLessonView: View {
    private let tones: [(n: Int, name: String, pinyin: String, hanzi: String, shape: String)] = [
        (1, "1st tone: high and flat", "mā", "妈", "―"),
        (2, "2nd tone: rising", "má", "麻", "／"),
        (3, "3rd tone: dips down then up", "mǎ", "马", "∨"),
        (4, "4th tone: sharp falling", "mà", "骂", "＼"),
        (5, "Neutral: short and light", "ma", "吗", "·")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Text("Mandarin has four tones plus a light neutral one. The same sound with a different tone is a different word. Tap each to hear it.")
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)

                ForEach(tones, id: \.n) { t in
                    Button {
                        Haptics.select()
                        Speaker.shared.speak(t.hanzi, rate: 0.35)
                    } label: {
                        HStack(spacing: Theme.s4) {
                            Text(t.shape)
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(Theme.tone(t.n))
                                .frame(width: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                ToneText(pinyin: t.pinyin, size: 26)
                                Text(t.name).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer()
                            Text(t.hanzi).font(Theme.hanzi(30)).foregroundStyle(Theme.textPrimary)
                            Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.accent)
                        }
                        .padding(Theme.s4)
                        .cardStyle()
                    }
                    .buttonStyle(PressableStyle())
                }

                Text("妈 mother · 麻 hemp · 马 horse · 骂 scold · 吗 question particle")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textTertiary)

                NavigationLink { ToneQuizView() } label: {
                    Label("Take the listening quiz", systemImage: "ear")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, Theme.s2)
            }
            .padding(Theme.s4)
        }
        .screenBackground()
        .navigationTitle("Pinyin & tones")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Hear a syllable, pick which tone it was.
struct ToneQuizView: View {
    /// Each row: the same syllable in tones 1-4 as (hanzi, pinyin).
    private static let sets: [[(String, String)]] = [
        [("妈", "mā"), ("麻", "má"), ("马", "mǎ"), ("骂", "mà")],
        [("八", "bā"), ("拔", "bá"), ("把", "bǎ"), ("爸", "bà")],
        [("书", "shū"), ("熟", "shú"), ("鼠", "shǔ"), ("树", "shù")],
        [("衣", "yī"), ("姨", "yí"), ("椅", "yǐ"), ("意", "yì")]
    ]

    @State private var set = 0
    @State private var answer = 0          // index 0-3 = tone 1-4
    @State private var picked: Int?
    @State private var correct = 0
    @State private var asked = 0

    var body: some View {
        VStack(spacing: Theme.s5) {
            Text("Score \(correct)/\(asked)")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)

            Button {
                Haptics.tap()
                play()
            } label: {
                Image(systemName: "speaker.wave.3.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.white)
                    .frame(width: 120, height: 120)
                    .background(Theme.gradientAccent, in: Circle())
            }
            .buttonStyle(PressableStyle())

            Text("Which tone did you hear?")
                .font(Theme.headline)
                .foregroundStyle(Theme.textPrimary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Theme.s3) {
                ForEach(0..<4, id: \.self) { i in
                    Button { choose(i) } label: {
                        VStack(spacing: 4) {
                            ToneText(pinyin: Self.sets[set][i].1, size: 28)
                            Text("Tone \(i + 1)").font(Theme.caption).foregroundStyle(Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Theme.s4)
                        .background(background(for: i), in: RoundedRectangle(cornerRadius: Theme.radius))
                        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.stroke))
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(picked != nil)
                }
            }

            if picked != nil {
                Button("Next") { next() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            Spacer()
        }
        .padding(Theme.s4)
        .screenBackground()
        .navigationTitle("Tone quiz")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { next(firstRound: true) }
    }

    private func background(for i: Int) -> Color {
        guard let picked else { return Theme.surface }
        if i == answer { return Color.green.opacity(0.25) }
        if i == picked { return Color.red.opacity(0.25) }
        return Theme.surface
    }

    private func play() {
        Speaker.shared.speak(Self.sets[set][answer].0, rate: 0.35)
    }

    private func choose(_ i: Int) {
        guard picked == nil else { return }
        picked = i
        asked += 1
        if i == answer { correct += 1; Haptics.success() } else { Haptics.warning() }
    }

    private func next(firstRound: Bool = false) {
        if firstRound && asked > 0 { return }
        picked = nil
        set = Int.random(in: 0..<Self.sets.count)
        answer = Int.random(in: 0..<4)
        play()
    }
}
