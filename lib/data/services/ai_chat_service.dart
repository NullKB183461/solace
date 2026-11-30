import '../models/alex_mode.dart';
import '../models/chat_message.dart';

class AiServiceException implements Exception {
  const AiServiceException(this.message, {this.offline = false});
  final String message;

  /// True when the device appears to be offline.
  final bool offline;

  @override
  String toString() => message;
}

class AlexReply {
  const AlexReply({
    required this.conversationId,
    required this.title,
    required this.mode,
    required this.userMessage,
    required this.assistantMessage,
  });

  final String conversationId;
  final String title;
  final AlexMode mode;
  final ChatMessage userMessage;
  final ChatMessage assistantMessage;
}

/// Contract for Alex. The backend does context assembly, memory retrieval,
/// generation and persistence; the UI only depends on this interface.
abstract class AiChatService {
  /// [clientMessageId] makes the call idempotent: retrying with the same id
  /// returns the reply that was already saved instead of generating another.
  Future<AlexReply> send({
    required String conversationId,
    required String clientMessageId,
    required String text,
    required AlexMode mode,
  });
}
