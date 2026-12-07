/// Alex's conversation modes. The value is sent to the backend, where it
/// selects a different system prompt (not just a label).
enum AlexMode {
  friend(
    'friend',
    'Friend',
    'Casual and warm. Vent, chat, or think out loud.',
  ),
  psychologist(
    'psychologist',
    'Psychologist-inspired',
    'Calm and reflective, with structured, evidence-informed ideas. Not therapy.',
  );

  const AlexMode(this.wire, this.label, this.blurb);

  /// Value stored in Firestore and sent to Cloud Functions.
  final String wire;
  final String label;
  final String blurb;

  String get shortLabel => this == AlexMode.friend ? 'Friend' : 'Reflective';

  static AlexMode fromWire(Object? value) => AlexMode.values.firstWhere(
    (m) => m.wire == value,
    orElse: () => AlexMode.friend,
  );
}
