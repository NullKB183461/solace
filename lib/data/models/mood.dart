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

  /// Display order everywhere moods are listed: heaviest to lightest, so
  /// selectors, filters and legends read the same way.
  static const scale = [stressed, low, okay, calm, joyful];

  /// Spoken description, e.g. "Calm, peaceful and steady".
  String get description => '$label, ${blurb.toLowerCase()}';

  /// Closest mood to an average score (e.g. 3.6 -> calm).
  static Mood fromScore(double score) {
    return Mood.values.reduce(
      (a, b) => (a.score - score).abs() <= (b.score - score).abs() ? a : b,
    );
  }
}
