#!/usr/bin/env python3
"""Build cedict.sqlite: the app's offline Chinese-English dictionary.

Inputs (pass paths):
  --cedict    CC-CEDICT text or .gz (cedict_1_0_ts_utf-8_mdbg)          CC BY-SA 4.0
  --hsk       vocabulary.json from npm hsk3.1-syllabus (HSK 3.0/3.1, 11,000 words, MIT)
  --subtlex   SUBTLEX-CH-WF.json (word frequency from film subtitles, npm subtlex-ch-wf)
  --out       output sqlite path

Schema: see docs/dictionary.md. The `gloss` and `is_primary` columns are computed here so the
iOS app and the clip pipeline show exactly the same short English for a word.
"""
import argparse, gzip, json, re, sqlite3, unicodedata

TONE = {'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔù', 'ü': 'ǖǘǚǜ'}


def syllable_to_mark(s: str) -> str:
    """'hao3' -> 'hǎo', 'lu:4' -> 'lǜ', 'ma5' -> 'ma', 'r5' -> 'r'. Non-syllables pass through."""
    m = re.fullmatch(r"([A-Za-zü:]+?)([1-5])", s)
    if not m:
        return s.replace('u:', 'ü').replace('U:', 'Ü')
    body, tone = m.group(1).replace('u:', 'ü').replace('U:', 'Ü').replace('v', 'ü'), int(m.group(2))
    if tone == 5:
        return body
    low = body.lower()
    # placement: a or e takes it; 'ou' -> o; else the last vowel
    if 'a' in low: idx = low.index('a')
    elif 'e' in low: idx = low.index('e')
    elif 'ou' in low: idx = low.index('o')
    else:
        idx = max((i for i, c in enumerate(low) if c in 'aeiouü'), default=-1)
        if idx < 0:  # 'm2', 'n2', 'ng2' etc.
            base = {'m': 'ḿ', 'n': 'ń'}  # rare interjections; good enough
            return base.get(low[0], low[0]) + body[1:] if tone == 2 else body
    ch = low[idx]
    marked = TONE[ch][tone - 1]
    if body[idx].isupper():
        marked = marked.upper()
    return body[:idx] + marked + body[idx + 1:]


def pinyin_marks(numbered: str) -> str:
    return ' '.join(syllable_to_mark(s) for s in numbered.split())


def pinyin_plain(numbered: str) -> str:
    """Search key: lowercase, no tones, no spaces. 'ni3 hao3' -> 'nihao', 'lu:4' -> 'lv'."""
    s = re.sub(r'[1-5]', '', numbered.lower()).replace('u:', 'v').replace('ü', 'v')
    return re.sub(r'[^a-z]', '', s)


LOW_VALUE = re.compile(r'^(CL:|surname |(old |archaic |Japanese |Taiwan )?variant of |see |also written |also pr\. |used in |abbr\. for |Kangxi radical|\(old\) )')


def make_gloss(senses, limit=40):
    """Short gloss, '; ' between senses, about <= limit chars, low-value senses only as fallback."""
    good = [s for s in senses if not LOW_VALUE.match(s)]
    pool = good or senses
    # senses that are only a grammar note, e.g. "(adverb of degree)", go last unless that's all there is
    words = [s for s in pool if not re.fullmatch(r'\([^()]*\)', s)]
    pool = words + [s for s in pool if s not in words] if words else pool
    clean = []
    for s in pool:
        s = re.sub(r'\s*\[[^\]]*\]', '', s)       # drop [pin1 yin1] refs
        s = re.sub(r'\|[^\s;,)]+', '', s)          # 個|个 -> 個 (keep simplified side below)
        s = re.sub(r'\s*\(Taiwan pr\.\)', '', s)
        s = re.sub(r'^\(bound form\)\s*', '', s)
        # drop a long trailing usage note if text remains: "to be (followed by substantives only)" -> "to be"
        s2 = re.sub(r'\s*\((?:[^()]*\s){2,}[^()]*\)\s*$', '', s).strip()
        s = (s2 if s2 else s).strip()
        if s and s not in clean:
            clean.append(s)
    out = ''
    for s in clean:
        cand = s if not out else out + '; ' + s
        if len(cand) > limit and out:
            break
        out = cand
    if len(out) > limit + 20:  # one very long first sense
        out = out[:limit].rsplit(' ', 1)[0].rstrip(',;( ') + '…'
    return out


def toned_key(p):  # 'Nǐ hǎo' -> 'nǐhǎo', for matching HSK readings to CEDICT readings
    return re.sub(r"[\s'’·-]", '', unicodedata.normalize('NFC', p.lower()))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--cedict', required=True)
    ap.add_argument('--hsk', required=True)
    ap.add_argument('--subtlex', required=True)
    ap.add_argument('--out', required=True)
    a = ap.parse_args()

    opener = gzip.open if a.cedict.endswith('.gz') else open
    meta_date = ''
    rows = []
    line_re = re.compile(r'^(\S+) (\S+) \[([^\]]*)\] /(.*)/\s*$')
    with opener(a.cedict, 'rt', encoding='utf-8') as f:
        for line in f:
            if line.startswith('#'):
                if line.startswith('#! date='):
                    meta_date = line.strip()[8:]
                continue
            m = line_re.match(line)
            if not m:
                continue
            trad, simp, pin, defs = m.groups()
            senses = [d.strip() for d in defs.split('/') if d.strip()]
            rows.append((simp, trad, pin, senses))

    # HSK 3.x: simplified -> [(level, toned key)], level 7 = the advanced 7-9 band
    hsk = {}
    for x in json.load(open(a.hsk, encoding='utf-8')):
        for e in (x if isinstance(x[0], list) else [x]):
            lvl = 7 if e[1] == '7-9' else int(e[1])
            hsk.setdefault(e[2], []).append((lvl, toned_key(e[3])))

    def hsk_level(simp, pin_marks):
        readings = hsk.get(simp)
        if not readings:
            return None
        k = toned_key(pin_marks)
        exact = [l for l, r in readings if r == k]
        return min(exact) if exact else min(l for l, _ in readings)

    # SUBTLEX-CH: word -> (rank, per million)
    sub = json.load(open(a.subtlex, encoding='utf-8'))
    freq = {}
    for i, r in enumerate(sorted(sub['data'], key=lambda r: -r['WCount'])):
        w = str(r['Word']).strip()
        if w and w not in freq:
            freq[w] = (i + 1, r['W/million'])

    # choose one primary entry per simplified form
    def score(r):
        simp, trad, pin, senses = r
        s = 0
        readings = hsk.get(simp)
        if readings:
            best_lvl = min(l for l, _ in readings)
            if (best_lvl, toned_key(pinyin_marks(pin))) in readings: s += 100
        if pin[:1].islower(): s += 20                       # proper nouns are capitalised
        good = [x for x in senses if not LOW_VALUE.match(x)]
        s += min(len(good), 5) * 3
        if not good: s -= 30
        if any(x.startswith('surname ') for x in senses) and len(senses) == 1: s -= 10
        return s

    best = {}
    for i, r in enumerate(rows):
        sc = score(r)
        if r[0] not in best or sc > best[r[0]][0]:
            best[r[0]] = (sc, i)
    primary = {i for _, i in best.values()}

    out = sqlite3.connect(a.out)
    out.executescript('''
    PRAGMA page_size=4096;
    DROP TABLE IF EXISTS entries; DROP TABLE IF EXISTS meta;
    CREATE TABLE entries (
      id INTEGER PRIMARY KEY,
      simplified TEXT NOT NULL,
      traditional TEXT NOT NULL,
      pinyin TEXT NOT NULL,        -- tone marks, space between syllables: "nǐ hǎo"
      pinyin_num TEXT NOT NULL,    -- CC-CEDICT numbered: "ni3 hao3"
      pinyin_plain TEXT NOT NULL,  -- search key: "nihao" (ü -> v)
      english TEXT NOT NULL,       -- all senses, "/" separated as in CC-CEDICT
      gloss TEXT NOT NULL,         -- short gloss for subtitles & cards, "; " separated, ~40 chars
      hsk INTEGER,                 -- HSK 3.x level 1-6, 7 = advanced band 7-9, NULL if not on the list
      freq_rank INTEGER,           -- SUBTLEX-CH rank (1 = most common), NULL if unseen
      freq_pm REAL,                -- SUBTLEX-CH occurrences per million words
      is_primary INTEGER NOT NULL  -- 1 for the single best entry per simplified form
    );
    CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
    ''')
    batch = []
    for i, (simp, trad, pin, senses) in enumerate(rows):
        h = hsk_level(simp, pinyin_marks(pin))
        fr = freq.get(simp)
        batch.append((simp, trad, pinyin_marks(pin), pin, pinyin_plain(pin), '/'.join(senses),
                      make_gloss(senses), h, fr[0] if fr else None,
                      fr[1] if fr else None, 1 if i in primary else 0))
    # insert most useful first so lookups without ORDER BY still look sensible
    batch.sort(key=lambda b: (-b[10], b[8] or 10**9, b[0]))
    out.executemany('INSERT INTO entries (simplified,traditional,pinyin,pinyin_num,pinyin_plain,english,gloss,hsk,freq_rank,freq_pm,is_primary) VALUES (?,?,?,?,?,?,?,?,?,?,?)', batch)
    out.executescript('''
    CREATE INDEX idx_simp ON entries(simplified, is_primary DESC);
    CREATE INDEX idx_trad ON entries(traditional);
    CREATE INDEX idx_plain ON entries(pinyin_plain);
    ''')
    maxlen = max(len(r[0]) for r in rows)
    out.executemany('INSERT INTO meta VALUES (?,?)', [
        ('schema_version', '1'), ('cedict_date', meta_date), ('entries', str(len(rows))),
        ('max_word_length', str(maxlen)),
        ('sources', 'CC-CEDICT (CC BY-SA 4.0, mdbg.net); HSK 3.1 syllabus word list; SUBTLEX-CH word frequency (Cai & Brysbaert 2010)'),
    ])
    out.commit()
    out.execute('VACUUM')
    out.close()
    missing_hsk = [w for w in hsk if w not in best]
    print('hsk levels:', dict(sorted(__import__('collections').Counter(r[7] for r in batch if r[10] == 1 and r[7]).items())))
    print(f'entries={len(rows)} primary={len(primary)} hsk_words={len(hsk)} hsk_not_in_cedict={len(missing_hsk)} {missing_hsk[:15]}')


if __name__ == '__main__':
    main()
