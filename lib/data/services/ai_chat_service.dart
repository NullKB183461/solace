import '../models/chat_message.dart';

class AiServiceException implements Exception {
  const AiServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Contract for the companion. The UI only depends on this interface, so a
/// real AI API can replace [MockAiChatService] without touching any screen.
abstract class AiChatService {
  Future<String> reply({
    required List<ChatMessage> history,
    required String message,
  });
}
