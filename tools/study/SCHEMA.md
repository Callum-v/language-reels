# Study package data schema (v1)

## words.json  -> Resources/words.json
{ "version": 1, "words": [ Word ] }   // ordered by rank, 1..1000
Word = {
  "rank": 1,                    // 1-based, order to learn in
  "hanzi": "我们",
  "pinyin": "wǒmen",            // tone marks, syllables joined per word (no spaces), common reading (e.g. 没 = méi, 了 = le, 得 = de)
  "english": "we; us",          // short, <= 30 chars, most useful sense for a beginner
  "pos": "pronoun",             // one of: noun, verb, adjective, adverb, pronoun, particle, measure, number, preposition, conjunction, interjection, phrase, time
  "hsk": 1,
  "example": { "hanzi": "我们去吃饭吧。", "pinyin": "Wǒmen qù chīfàn ba.", "english": "Let's go eat." }
}
Tiers: first 100 = rank 1-100, first 500 = 1-500, first 1000 = 1-1000. Daily batches = consecutive groups of 10 (batch 1 = ranks 1-10).

## grammar.json -> Resources/grammar.json
{ "version": 1, "lessons": [ Lesson ] }
Lesson = {
  "id": "word-order",           // kebab-case, unique
  "order": 1,
  "title": "Word order: Subject–Verb–Object",
  "summary": "one line",
  "rule": "plain-English explanation, 2-5 short paragraphs separated by \n\n, for a total beginner",
  "pattern": "Subject + Verb + Object",   // formula shown big
  "examples": [ Example ],      // 3-5
  "quiz": [ Question ]          // exactly 3
}
Example = {
  "parts": [ { "text": "我", "role": "subject" }, { "text": "喜欢", "role": "verb" }, { "text": "茶", "role": "object" }, { "text": "。", "role": "other" } ],
  "pinyin": "Wǒ xǐhuan chá.",
  "english": "I like tea."
}
// parts concatenated = full hanzi sentence. role is one of:
// subject, verb, object, time, place, measure, negation, particle, adjective, adverb, question, connector, other
Question = { "prompt": "Which is correct?", "choices": ["...","...","..."], "answer": 0, "explanation": "short why" }
// choices 3-4 strings (may contain hanzi + pinyin in parentheses), answer = index
