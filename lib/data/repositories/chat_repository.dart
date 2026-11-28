import '../models/chat_message.dart';

abstract class ChatRepository {
  Future<List<ChatSession>> getSessions();
  Future<ChatSession> saveSession(ChatSession session);
  Future<void> deleteSession(String id);
  Future<void> clear();
}
