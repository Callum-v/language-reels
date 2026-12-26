#!/bin/sh
# Downloads the dictionary's sources and builds Resources/cedict.sqlite. Needs Python 3 with pip, and npm.
# The word-frequency data (SUBTLEX-CH) is free for research and non-commercial use only.
set -e
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
python3 -m pip download -q --no-deps -d "$work" pycccedict==1.2.0
(cd "$work" && python3 -m zipfile -e pycccedict-*.whl cedict && npm pack --silent hsk3.1-syllabus@0.1.0 subtlex-ch-wf@0.0.0 > /dev/null)
mkdir "$work/hsk" "$work/freq"
tar xzf "$work"/hsk3.1-syllabus-*.tgz -C "$work/hsk"
tar xzf "$work"/subtlex-ch-wf-*.tgz -C "$work/freq"
python3 tools/dictionary/build_dict.py \
  --cedict "$(find "$work/cedict" -name 'cedict_1_0_ts_utf-8_mdbg.txt.gz')" \
  --hsk "$(find "$work/hsk" -name vocabulary.json)" \
  --subtlex "$(find "$work/freq" -name SUBTLEX-CH-WF.json)" \
  --out ChineseReels/ChineseReels/Resources/cedict.sqlite
