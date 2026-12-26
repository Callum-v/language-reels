# Clip manifest schema (v1)

The app reads one JSON file, `manifest.json`. The clip pipeline writes it; the app never writes it.
It is bundled in the app at `ChineseReels/Resources/manifest.json`, and the app can also load it
from a URL (Settings → "Manifest URL"), e.g. a raw GitHub link.

```jsonc
{
  "version": 1,
  "clips": [
    {
      "id": "clip-001",                 // unique, stable, [a-z0-9-]
      "title": "Ordering coffee",       // English, short
      "titleZh": "点咖啡",               // optional
      "level": 1,                       // optional, 1-6 (rough HSK level), used for sorting
      "duration": 14.2,                 // seconds
      "video": {
        "file": "clip-001.mp4",         // optional: file bundled in Resources/Clips/
        "url": "https://…/clip-001.mp4" // optional: remote MP4/HLS. "file" wins if both exist.
      },
      "source": {                       // optional attribution
        "name": "Channel or creator",
        "url": "https://…",
        "license": "CC BY 4.0"
      },
      "segments": [                     // one per sentence/subtitle line, in time order
        {
          "start": 0.00, "end": 2.40,   // seconds from clip start
          "text": "你好，我要一杯咖啡。",   // full sentence in hanzi (with punctuation)
          "pinyin": "nǐ hǎo, wǒ yào yì bēi kāfēi.", // optional, tone marks
          "english": "Hi, I'd like a coffee.",      // sentence translation
          "words": [                    // tokens in order. Punctuation tokens MAY be included
            {                           //   with "punct": true and no pinyin/english.
              "hanzi": "你好",
              "pinyin": "nǐ hǎo",        // tone marks (not numbers), space between syllables
              "english": "hello; hi",   // short gloss, "; " between senses, max ~40 chars
              "start": 0.00, "end": 0.62, // optional word timing (Whisper word timestamps)
              "hsk": 1                  // optional HSK level 1-6
            },
            { "hanzi": "，", "punct": true }
          ]
        }
      ]
    }
  ]
}
```

## Rules
- Times are seconds as numbers. Word times, when present, sit inside their segment.
- `pinyin` uses tone marks (`nǐ hǎo`), not tone numbers (`ni3 hao3`).
- A word's `hanzi` is the flashcard key: the same word in two clips is one card.
- Unknown keys are ignored, so the pipeline may add fields (e.g. `"traditional"`).
- Required: `version`, `clips[].id`, `title`, `duration`, `segments[].start/end/text/english`,
  `words[].hanzi`, and `pinyin` + `english` on every non-punct word.
