#!/bin/zsh
# Checks how the feed picks reels, then plays the bundled clips through for made-up learners and shows how well each builds on the ones before.
#   tools/reel-order-check/run.sh            summary
#   tools/reel-order-check/run.sh -v         every reel in order
cd "${0:A:h}/../.."
app=ChineseReels/ChineseReels
out=$(mktemp -d)/reel-order-check
swiftc -O -o "$out" tools/reel-order-check/main.swift $app/Models/{Clip,Card}.swift $app/Stores/{FSRS,Persistence}.swift \
  $app/Features/Feed/{ReelPicker,FeedHistory,ViewingStats}.swift $app/Features/ReelAnalysis/{ReelCriteria,CaptionExtractor,SpeechPace}.swift && "$out" $app/Resources/manifest.json "$@"
