import '../models/alex_mode.dart';
import '../models/chat_message.dart';

/// Conversation history with Alex. Conversations and messages are written by
/// the backend when a message is sent; the client reads them and may rename,
/// switch mode, or delete.
abstract class ChatRepository {
  /// Live list of conversations, most recent first.
  Stream<List<ChatSession>> watchSessions({int limit = 60});

  /// A page of messages, oldest first. Pass [beforeIndex] for older pages.
  Future<MessagePage> getMessages(
    String conversationId, {
    int? beforeIndex,
    int limit = 30,
  });

  Future<void> setMode(String conversationId, AlexMode mode);
  Future<void> rename(String conversationId, String title);
  Future<void> deleteSession(String conversationId);

  /// A fresh id for a conversation that is not saved yet.
  String newConversationId();
}
