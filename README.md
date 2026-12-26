# Language Reels

**Learn Chinese by scrolling short videos.** Tap any word you hear, save it as a flashcard, and review it just before you'd forget it.

An iPhone app prototype in Swift and SwiftUI, made for complete beginners. I designed and directed it; AI coding agents (Claude) wrote the code.

<p>
  <img src="docs/onboarding.png" width="240" alt="Welcome screen: Learn Chinese by scrolling">
  <img src="docs/reels.png" width="240" alt="A reel with a tappable Chinese transcript, pinyin and English">
</p>

*Screenshots are from an early build in the iPhone simulator.*

## What it does

- **Reels:** a vertical video feed. Every word of the transcript is a button with characters, pinyin (pronunciation) and English.
- **Cards:** flashcards scheduled with FSRS, a published spaced-repetition formula.
- **Study:** 1,000 common words and 18 grammar lessons.
- **Practice:** tone, listening and pinyin drills.
- **Discover:** stroke order, saved sentences, and clips ranked by how many of their words you already know.
- **Progress:** streaks, points, achievements and an estimated level.

There is no account and no server. Words and progress stay on the phone.

## How a video becomes a lesson

```mermaid
flowchart LR
    A[Video] --> B[Speed check]
    B --> C[Speech to text]
    C --> D[Chinese-only check]
    D --> E[Hide on-screen text]
    E --> F[Split into words]
    F --> G[Tap, save, review]
```

Cheap checks run first, so slow work is rarely spent on a video that will be rejected.

| Step | How | Code |
|---|---|---|
| Speed check | Counts syllables from loudness alone, without recognising words | [`SpeechPace.swift`](ChineseReels/ChineseReels/Features/ReelAnalysis/SpeechPace.swift) |
| Speech to text | Apple's speech recognition, on the phone | [`CaptionExtractor.swift`](ChineseReels/ChineseReels/Features/ReelAnalysis/CaptionExtractor.swift) |
| Chinese-only check | Rejects mixed languages, Cantonese and unclear speech | [`ReelCriteria.swift`](ChineseReels/ChineseReels/Features/ReelAnalysis/ReelCriteria.swift) |
| Hide on-screen text | Finds titles and subtitles, then frames the part of the picture without them | [`TextFinder.swift`](ChineseReels/ChineseReels/Features/ReelAnalysis/TextFinder.swift), [`TextCover.swift`](ChineseReels/ChineseReels/Features/ReelAnalysis/TextCover.swift) |
| Split into words | Dynamic programming: fewest words, then the most common ones | [`ChineseDictionary.swift`](ChineseReels/ChineseReels/Dictionary/ChineseDictionary.swift) |

## Decisions and results

- **Word splitting.** Chinese has no spaces. Taking the longest match first turned 有机会 ("have the chance") into 有机 ("organic") + 会. Comparing whole splits instead cut the lines with a bad cut from 23 to 8, out of 434 lines from 41 clips. The reference splits were made by software and haven't been checked by a Chinese speaker.
- **Speech only.** Reading on-screen text as well as speech added words nobody said. In a small test on 6 videos, character errors were 9% with both and 3% with speech only.
- **Hiding text by framing.** The first version erased on-screen text and rebuilt the picture behind it. It was slow and left blurs. Framing the clear part, along with other speed work, cut preparation from 16.3 s to 2.1 s per video on a Mac. The cost is that about half the suitable videos are skipped.

## Status and limits

- It's a prototype. It has run in the iPhone simulator, not yet on a real iPhone.
- This repository leaves out an experimental video source and the clips of real people. The feed here plays 35 generated clips with synthetic voices, so the video checks above are included but not connected to a source.
- The five packages have unit tests. The main app doesn't yet.
- Word meanings and example sentences haven't been reviewed by a native speaker.

## Run it

You need a Mac with a recent version of Xcode, Python 3 and npm.

1. Build the dictionary: `tools/dictionary/build.sh`. The app needs it, and it isn't stored here because of its licence.
2. Open `ChineseReels/ChineseReels.xcodeproj`.
3. Choose an iPhone simulator and press Run.

## Layout

```
ChineseReels/   the app: screens, stores, dictionary, video checks
Packages/       Study, Practice, Discover, Incentives, Onboarding (rules and screens kept apart)
tools/          dictionary builder and check scripts
docs/           clip format and dictionary notes
```

## Credits

- Dictionary: [CC-CEDICT](https://www.mdbg.net/chinese/dictionary?page=cc-cedict), CC BY-SA 4.0
- Word frequency: SUBTLEX-CH (Cai & Brysbaert, 2010), research and non-commercial use
- Word levels: HSK 3.1 syllabus, from the `hsk3.1-syllabus` package (MIT)
- Stroke order: [Make Me a Hanzi](https://github.com/skishore/makemeahanzi), Arphic Public License ([licence texts](Packages/Discover/LICENSES))
- Synthetic voices: Kokoro-82M v1.1-zh (Apache 2.0) and espeak-ng

No licence is granted for the rest of the code yet.
