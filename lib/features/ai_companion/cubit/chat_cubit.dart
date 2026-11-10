import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

class ChatState {
  const ChatState({
    this.status = LoadStatus.loading,
    required this.current,
    this.sessions = const [],
    this.typing = false,
    this.failedText,
  });

  final LoadStatus status;

  /// The conversation on screen (saved once the first message is sent).
  final ChatSession current;
  final List<ChatSession> sessions;
  final bool typing;

  /// Set when the last reply failed, so the UI can offer a retry.
  final String? failedText;

  List<ChatMessage> get messages => current.messages;

  ChatState copyWith({
    LoadStatus? status,
    ChatSession? current,
    List<ChatSession>? sessions,
    bool? typing,
    String? failedText,
    bool clearFailure = false,
  }) {
    return ChatState(
      status: status ?? this.status,
      current: current ?? this.current,
      sessions: sessions ?? this.sessions,
      typing: typing ?? this.typing,
      failedText: clearFailure ? null : (failedText ?? this.failedText),
    );
  }
}

ChatSession _freshSession() => ChatSession(
  id: newId(),
  title: 'New conversation',
  messages: const [],
  updatedAt: DateTime.now(),
);

class ChatCubit extends Cubit<ChatState> {
  ChatCubit(this._repository, this._ai)
    : super(ChatState(current: _freshSession())) {
    load();
  }

  final ChatRepository _repository;
  final AiChatService _ai;

  Future<void> load() async {
    emit(state.copyWith(status: LoadStatus.loading));
    try {
      final sessions = await _repository.getSessions();
      emit(state.copyWith(status: LoadStatus.ready, sessions: sessions));
    } catch (_) {
      emit(state.copyWith(status: LoadStatus.error));
    }
  }

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.typing) return;

    final userMessage = ChatMessage(
      id: newId(),
      text: trimmed,
      isUser: true,
      sentAt: DateTime.now(),
    );
    final withUser = state.current.copyWith(
      messages: [...state.current.messages, userMessage],
      title: state.current.messages.isEmpty ? _titleFrom(trimmed) : null,
      updatedAt: DateTime.now(),
    );
    emit(state.copyWith(current: withUser, typing: true, clearFailure: true));
    await _askCompanion(trimmed);
  }

  Future<void> retry() async {
    final text = state.failedText;
    if (text == null || state.typing) return;
    emit(state.copyWith(typing: true, clearFailure: true));
    await _askCompanion(text);
  }

  Future<void> _askCompanion(String text) async {
    try {
      final history = state.current.messages;
      final answer = await _ai.reply(history: history, message: text);
      final reply = ChatMessage(
        id: newId(),
        text: answer,
        isUser: false,
        sentAt: DateTime.now(),
      );
      final updated = state.current.copyWith(
        messages: [...state.current.messages, reply],
        updatedAt: DateTime.now(),
      );
      await _repository.saveSession(updated);
      emit(
        state.copyWith(
          current: updated,
          typing: false,
          sessions: _upsert(state.sessions, updated),
        ),
      );
    } catch (_) {
      emit(state.copyWith(typing: false, failedText: text));
    }
  }

  void newChat() => emit(
    state.copyWith(current: _freshSession(), typing: false, clearFailure: true),
  );

  void openSession(String id) {
    final index = state.sessions.indexWhere((s) => s.id == id);
    if (index == -1) return;
    emit(
      state.copyWith(
        current: state.sessions[index],
        typing: false,
        clearFailure: true,
      ),
    );
  }

  Future<void> deleteSession(String id) async {
    await _repository.deleteSession(id);
    final remaining = state.sessions.where((s) => s.id != id).toList();
    emit(
      state.copyWith(
        sessions: remaining,
        current: state.current.id == id ? _freshSession() : null,
      ),
    );
  }

  Future<void> clearAll() async {
    await _repository.clear();
    emit(state.copyWith(sessions: const [], current: _freshSession()));
  }

  static List<ChatSession> _upsert(
    List<ChatSession> list,
    ChatSession session,
  ) {
    final out = list.where((s) => s.id != session.id).toList()..add(session);
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  static String _titleFrom(String text) {
    final words = text.split(RegExp(r'\s+'));
    final title = words.take(5).join(' ');
    return words.length > 5 ? '$title...' : title;
  }
}
