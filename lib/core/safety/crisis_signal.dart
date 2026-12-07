/// Phrases that may mean someone is thinking about suicide or self-harm.
/// Mirrors the backend's list (functions/src/lib/text.ts), so support shows
/// at once, even offline or if Alex can't reply. It errs on the side of
/// offering help; it is not a judgement about the person.
final _patterns = <RegExp>[
  RegExp(
    r"\b(kill|killing|end|ending|take|taking)\s+(myself|my life|my own life)\b",
    caseSensitive: false,
  ),
  RegExp(r'\bsuicid', caseSensitive: false),
  RegExp(
    r'\b(self[- ]?harm|hurt(ing)? myself|cut(ting)? myself)\b',
    caseSensitive: false,
  ),
  RegExp(
    r"\b(don'?t|do not) want to (live|be alive|exist)\b",
    caseSensitive: false,
  ),
  RegExp(r'\bbetter off (dead|without me)\b', caseSensitive: false),
  RegExp(r'\bno reason to live\b', caseSensitive: false),
];

bool mayIndicateCrisis(String text) => _patterns.any((p) => p.hasMatch(text));
