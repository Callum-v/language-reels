#!/bin/zsh
# Builds and starts the speech helper for the iOS simulator. A real iPhone doesn't need it.
cd "${0:A:h}/../.."
app=ChineseReels/ChineseReels/Features/ReelAnalysis
out=${TMPDIR:-/tmp}/chinesereels-speech-helper
swiftc -O -o "$out" tools/speech-helper/main.swift $app/{CaptionExtractor,SpeechPace,TextFinder,TextCover}.swift && exec "$out"
