import 'alex_mode.dart';

enum MessageStatus { sent, sending, failed }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.sentAt,
    this.index = -1,
    this.status = MessageStatus.sent,
    this.crisis = false,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime sentAt;

  /// Position in the conversation (assigned by the server; -1 while sending).
  final int index;
  final MessageStatus status;

  /// A reply the backend wrote with crisis guidance (the user's message may
  /// have signalled risk). The app then keeps support resources in view.
  final bool crisis;

  ChatMessage copyWith({MessageStatus? status}) => ChatMessage(
    id: id,
    text: text,
    isUser: isUser,
    sentAt: sentAt,
    index: index,
    status: status ?? this.status,
    crisis: crisis,
  );
}

/// Conversation metadata (messages are loaded separately, in pages).
class ChatSession {
  const ChatSession({
    required this.id,
    required this.title,
    required this.mode,
    required this.updatedAt,
    this.preview = '',
    this.messageCount = 0,
  });

  final String id;
  final String title;
  final AlexMode mode;
  final DateTime updatedAt;
  final String preview;
  final int messageCount;
}

/// One page of messages, oldest first.
class MessagePage {
  const MessagePage({required this.messages, required this.hasMore});

  final List<ChatMessage> messages;
  final bool hasMore;
}
