/// Five-step mood scale. [score] drives charts and averages.
enum Mood {
  joyful('Joyful', 5, 'Light and bright'),
  calm('Calm', 4, 'Peaceful and steady'),
  okay('Okay', 3, 'Neither up nor down'),
  low('Low', 2, 'A little heavy'),
  stressed('Stressed', 1, 'Tense or overwhelmed');

  const Mood(this.label, this.score, this.blurb);

  final String label;
  final int score;
  final String blurb;

  /// Closest mood to an average score (e.g. 3.6 -> calm).
  static Mood fromScore(double score) {
    return Mood.values.reduce(
      (a, b) => (a.score - score).abs() <= (b.score - score).abs() ? a : b,
    );
  }
}
