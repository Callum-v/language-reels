#!/bin/zsh
# Checks how the app splits Chinese sentences into words, using the app's real dictionary code.
cd "${0:A:h}/../.."
app=ChineseReels/ChineseReels
out=$(mktemp -d)/word-split-check
# The Word extension at the end of ChineseDictionary.swift needs the app's Clip.swift.
swiftc -O -o "$out" tools/word-split-check/main.swift $app/Dictionary/*.swift $app/Models/Clip.swift && "$out" $app/Resources
