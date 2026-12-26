#!/usr/bin/env python3
"""Builds Packages/Discover/Sources/DiscoverCore/Resources/{strokes,hsk_words}.json.

strokes.json: Make Me a Hanzi graphics.txt (Arphic Public License) subset to every character
in HSK 1-4 words, plus every character in the bundled manifest.
hsk_words.json: HSK 1-3 words from cedict.sqlite (primary entries), sorted by frequency.

Usage: python3 -I build_discover_data.py <graphics.txt> <cedict.sqlite> <manifest.json> <out_dir>
graphics.txt: https://raw.githubusercontent.com/skishore/makemeahanzi/master/graphics.txt
"""
import json, sqlite3, sys, os

graphics, db, manifest, out = sys.argv[1:5]
con = sqlite3.connect(db)
chars = set()
for (s,) in con.execute("select simplified from entries where hsk between 1 and 4"):
    chars.update(s)
m = json.load(open(manifest, encoding="utf-8"))
for c in m["clips"]:
    for seg in c["segments"]:
        chars.update(seg["text"])

strokes = {}
with open(graphics, encoding="utf-8") as f:
    for line in f:
        g = json.loads(line)
        ch = g["character"]
        if ch in chars:
            # medians rounded to ints already; keep compact keys
            strokes[ch] = {"s": g["strokes"], "m": g["medians"]}
json.dump({"source": "Make Me a Hanzi graphics.txt (Arphic Public License)", "chars": strokes},
          open(os.path.join(out, "strokes.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

words = []
seen = set()
for s, p, g, h, r in con.execute(
        "select simplified, pinyin, gloss, hsk, freq_rank from entries "
        "where hsk between 1 and 3 and is_primary=1 order by hsk, coalesce(freq_rank, 999999)"):
    if s in seen: continue
    seen.add(s)
    words.append({"h": s, "p": p, "e": g, "l": h, "r": r})
json.dump({"source": "HSK 3.1 syllabus levels; CC-CEDICT glosses (CC BY-SA 4.0)", "words": words},
          open(os.path.join(out, "hsk_words.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
print(f"strokes: {len(strokes)}/{len(chars)} chars; hsk words: {len(words)}")
