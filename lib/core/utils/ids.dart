import 'dart:math';

final _random = Random.secure();
const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

/// Random 20-character id (same shape as Firestore auto-ids), safe to create
/// offline and unique across devices.
String newId() => List.generate(
  20,
  (_) => _alphabet[_random.nextInt(_alphabet.length)],
).join();
