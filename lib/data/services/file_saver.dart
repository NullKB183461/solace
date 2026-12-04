import 'package:flutter/services.dart';

/// Saves a file where the user chooses (Android's "Save to" picker).
abstract class FileSaver {
  /// Returns true when saved, false when the user closed the picker.
  /// Throws [FileSaveException] if the file couldn't be written.
  Future<bool> saveText({
    required String fileName,
    required String text,
    String mimeType = 'application/json',
  });
}

class FileSaveException implements Exception {
  const FileSaveException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Backed by MainActivity's `solace/export` channel.
class PlatformFileSaver implements FileSaver {
  static const _channel = MethodChannel('solace/export');

  @override
  Future<bool> saveText({
    required String fileName,
    required String text,
    String mimeType = 'application/json',
  }) async {
    try {
      final saved = await _channel.invokeMethod<bool>('saveText', {
        'fileName': fileName,
        'text': text,
        'mimeType': mimeType,
      });
      return saved ?? false;
    } on MissingPluginException {
      throw const FileSaveException("Saving files isn't available here.");
    } on PlatformException catch (e) {
      throw FileSaveException(e.message ?? "Couldn't save the file.");
    }
  }
}
