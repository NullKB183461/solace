int _counter = 0;

/// Unique-enough local id. A backend would assign real ids later.
String newId() => '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';
