# Offline dictionary (`cedict.sqlite`)

Lives at `ChineseReels/ChineseReels/Resources/cedict.sqlite` (~23 MB, read-only). It isn't in this repository because
of the frequency data's licence: run `tools/dictionary/build.sh` to make it.
Built by `tools/dictionary/build_dict.py`. Shared by the app and the clip pipeline so both show the same glosses.
For common words the app shows the everyday meaning and reading from `Dictionary/EverydayMeanings.swift` instead;
the bundled clips keep the glosses stored in the manifest.

## Sources
| Data | Source | License |
|---|---|---|
| Headwords, pinyin, English | CC-CEDICT 2023-11-07 (122,143 entries, via PyPI `pycccedict` 1.2.0) | CC BY-SA 4.0 — credit "CC-CEDICT, MDBG" in the app's About/Settings |
| HSK level | HSK 3.1 syllabus, 11,000 words (npm `hsk3.1-syllabus`) | MIT |
| Frequency | SUBTLEX-CH word frequency from film/TV subtitles (Cai & Brysbaert 2010, npm `subtlex-ch-wf`) | free for research/non-commercial; check before any App Store release |

## Table `entries`
| column | example | notes |
|---|---|---|
| `simplified` | 咖啡 | indexed |
| `traditional` | 咖啡 | indexed |
| `pinyin` | kā fēi | tone marks, space between syllables (manifest format) |
| `pinyin_num` | ka1 fei1 | CC-CEDICT numbered; tone 5 = neutral |
| `pinyin_plain` | kafei | search key: lowercase, no tones/spaces, ü → v; indexed |
| `english` | coffee (loanword) | all senses, `/` separated |
| `gloss` | coffee (loanword) | short gloss, `; ` between senses, ~40 chars. **Use this for subtitles and new cards.** |
| `hsk` | 2 | HSK 3.x level 1–6; 7 = advanced band 7–9; NULL if not listed. Per reading (行 xíng=3, háng=5) |
| `freq_rank` | 746 | SUBTLEX-CH rank, 1 = most common (的). NULL if unseen |
| `freq_pm` | 52.3 | occurrences per million words |
| `is_primary` | 1 | exactly one row per `simplified` is primary: the reading that matches HSK, then common noun over proper noun, then most senses |

Table `meta`: `schema_version`, `cedict_date`, `entries`, `max_word_length`, `sources`.

## Swift (`ChineseReels/Dictionary/`)
```swift
let dict = ChineseDictionary.shared              // nil only if the DB is missing from the bundle
dict?.best("咖啡")                                 // DictEntry: pinyin, gloss, senses, hsk, frequencyRank, tones
dict?.lookup("行")                                 // all readings, primary first
dict?.bestOrComposed("打篮球")                     // falls back to parts: "to beat + basketball"
dict?.search(pinyin: "nihao")                      // also "ni3 hao3", "nǐ hǎo"
dict?.search(english: "coffee")
dict?.segment("我要一杯咖啡")                       // ["我","要","一","杯","咖啡"] fewest words, then the most common
word.dictEntry                                     // for a manifest Word
Speaker.shared.speak("咖啡")                        // audio: the app's Stores/Speaker.swift (offline zh-CN voice)
```
Better voice: Settings → Accessibility → Spoken Content → Voices → Chinese (China) → download an Enhanced/Premium voice.
`Speaker` uses it automatically if it picks the highest-quality installed zh-CN voice:
`AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "zh-CN" }.max { $0.quality.rawValue < $1.quality.rawValue }`.

**Which English to show:** the manifest's word `english` is the context-aware meaning (块 in "二十块" = "yuan", not "lump").
Show it on the subtitle chip. Show `DictEntry.senses` in the word detail sheet. Use the manifest English for a new card,
falling back to `gloss` when the manifest has none.

## Python (clip pipeline)
```python
from cedict_lookup import Cedict          # tools/dictionary/cedict_lookup.py, stdlib only
d = Cedict("ChineseReels/ChineseReels/Resources/cedict.sqlite")
d.word("了", pinyin_hint="le")            # picks the reading pypinyin chose -> {'hanzi','pinyin','english','hsk'}
d.segment("我要一杯咖啡")
```
CLI: `python3 tools/dictionary/cedict_lookup.py <db> manifest.json` fills any missing `pinyin`/`english`/`hsk`
(add `--overwrite` to replace english/hsk with dictionary values; pinyin is never overwritten).

## Build
```
tools/dictionary/build.sh
```
Downloads the three sources above and runs `build_dict.py`. For the newest CC-CEDICT, download it from mdbg.net and pass
the .gz (or .txt) to `build_dict.py --cedict`.
