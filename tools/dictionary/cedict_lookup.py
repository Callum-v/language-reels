#!/usr/bin/env python3
"""Look up words in the app's cedict.sqlite so the clip pipeline writes the same glosses the app shows.

Library use (pipeline):
    from cedict_lookup import Cedict
    d = Cedict("ChineseReels/ChineseReels/Resources/cedict.sqlite")
    d.word("咖啡")                      # {'hanzi':'咖啡','pinyin':'kā fēi','english':'coffee (loanword)','hsk':2,...}
    d.word("了", pinyin_hint="le")      # pick the reading that matches pypinyin's context-aware output

CLI (fill pinyin/english/hsk on every word of a manifest from the dictionary):
    python3 cedict_lookup.py DB manifest.json [--overwrite] [-o out.json]
Without --overwrite only missing fields are filled. With it, english/hsk are replaced by the
dictionary's (pinyin is kept if present, because pypinyin handles tone sandhi/context better).
"""
import json, re, sqlite3, sys, unicodedata

COLS = "simplified, traditional, pinyin, pinyin_num, gloss, hsk, freq_rank, is_primary"


def plain(p: str) -> str:
    """'Nǐ hǎo' / 'ni3 hao3' / 'lü' -> 'nihao' / 'nihao' / 'lv' (same as the DB's pinyin_plain)."""
    p = p.lower().replace("u:", "v").replace("ü", "v")
    p = "".join(c for c in unicodedata.normalize("NFD", p) if unicodedata.category(c) != "Mn")
    p = p.replace("ü", "v")
    return re.sub(r"[^a-z]", "", p)


def tone_key(p: str) -> str:
    """Pinyin with tones but no spaces/case, for exact reading matches: 'Lǚ xíng' -> 'lǚxíng'."""
    return re.sub(r"[\s'’-]", "", unicodedata.normalize("NFC", p.lower()))


class Cedict:
    def __init__(self, path: str):
        self.db = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
        self.max_len = int(self.db.execute("select value from meta where key='max_word_length'").fetchone()[0])

    def entries(self, hanzi: str):
        rows = self.db.execute(f"select {COLS} from entries where simplified=? order by is_primary desc, id", (hanzi,)).fetchall()
        if not rows:
            rows = self.db.execute(f"select {COLS} from entries where traditional=? order by is_primary desc, id", (hanzi,)).fetchall()
        return [dict(zip(["simplified", "traditional", "pinyin", "pinyin_num", "gloss", "hsk", "freq_rank", "is_primary"], r)) for r in rows]

    def best(self, hanzi: str, pinyin_hint: str | None = None):
        es = self.entries(hanzi)
        if not es:
            return None
        if pinyin_hint:
            for e in es:  # exact tones first, then toneless (handles neutral-tone / sandhi differences)
                if tone_key(e["pinyin"]) == tone_key(pinyin_hint):
                    return e
            for e in es:
                if plain(e["pinyin"]) == plain(pinyin_hint):
                    return e
        return es[0]

    def segment(self, text: str):
        """Greedy longest-match split, same algorithm as ChineseDictionary.segment in the app."""
        out, i = [], 0
        while i < len(text):
            n = min(self.max_len, len(text) - i)
            while n > 1 and not self.entries(text[i:i + n]):
                n -= 1
            out.append(text[i:i + n]); i += n
        return out

    def word(self, hanzi: str, pinyin_hint: str | None = None):
        """Manifest-ready word dict (schema.md), or None if neither the word nor its parts are known."""
        e = self.best(hanzi, pinyin_hint)
        if e:
            w = {"hanzi": hanzi, "pinyin": e["pinyin"], "english": e["gloss"]}
            if pinyin_hint:
                w["pinyin"] = pinyin_hint  # keep context-aware reading
            if e["hsk"]: w["hsk"] = e["hsk"]
            if e["traditional"] != hanzi: w["traditional"] = e["traditional"]
            return w
        parts = [self.best(p) for p in self.segment(hanzi)]
        parts = [p for p in parts if p]
        if not parts:
            return None
        w = {"hanzi": hanzi,
             "pinyin": pinyin_hint or " ".join(p["pinyin"] for p in parts),
             "english": " + ".join(p["gloss"].split("; ")[0] for p in parts)}
        return w


def annotate(db_path, manifest_path, overwrite=False, out_path=None):
    d = Cedict(db_path)
    m = json.load(open(manifest_path, encoding="utf-8"))
    n = miss = 0
    for c in m["clips"]:
        for s in c["segments"]:
            for w in s.get("words", []):
                if w.get("punct"):
                    continue
                n += 1
                info = d.word(w["hanzi"], w.get("pinyin"))
                if not info:
                    miss += 1; continue
                for k in ("pinyin", "english", "hsk", "traditional"):
                    if k in info and (overwrite and k != "pinyin" or not w.get(k)):
                        w[k] = info[k]
    json.dump(m, open(out_path or manifest_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"words={n} not_in_dictionary={miss}", file=sys.stderr)


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("db"); ap.add_argument("manifest")
    ap.add_argument("--overwrite", action="store_true"); ap.add_argument("-o", "--out")
    a = ap.parse_args()
    annotate(a.db, a.manifest, a.overwrite, a.out)
