import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../core/backend/backend_callable.dart';
import '../models/alex_mode.dart';
import '../models/chat_message.dart';
import '../repositories/chat_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/ai_chat_service.dart';
import 'firebase_session.dart';

/// users/{uid}/conversations/{cid}(/messages/{mid})
class FirestoreChatRepository implements ChatRepository {
  FirestoreChatRepository(this._session, this._functions);

  final FirebaseSession _session;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _col =>
      _session.collection('conversations');

  @override
  Stream<List<ChatSession>> watchSessions({int limit = 60}) => _col
      .orderBy('updatedAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((snap) => snap.docs.map(_sessionFrom).toList());

  @override
  Future<MessagePage> getMessages(
    String conversationId, {
    int? beforeIndex,
    int limit = 30,
  }) async {
    Query<Map<String, dynamic>> q = _col
        .doc(conversationId)
        .collection('messages')
        .orderBy('index', descending: true);
    if (beforeIndex != null) q = q.where('index', isLessThan: beforeIndex);
    final snap = await q.limit(limit).get();
    final messages = snap.docs.map(_messageFrom).toList().reversed.toList();
    return MessagePage(messages: messages, hasMore: snap.docs.length == limit);
  }

  @override
  Future<void> setMode(String conversationId, AlexMode mode) =>
      FirebaseSession.commit(
        _col.doc(conversationId).update({'mode': mode.wire}),
      );

  @override
  Future<void> rename(String conversationId, String title) =>
      FirebaseSession.commit(
        _col.doc(conversationId).update({
          'title': title.trim(),
          'titleSource': 'user',
        }),
      );

  @override
  Future<void> deleteSession(String conversationId) async {
    await _functions.backendCallable('deleteConversation').call<Object?>({
      'conversationId': conversationId,
    });
  }

  @override
  String newConversationId() => _col.doc().id;

  static ChatSession _sessionFrom(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    return ChatSession(
      id: d.id,
      title: (data['title'] as String?)?.trim().isNotEmpty == true
          ? data['title'] as String
          : 'New conversation',
      mode: AlexMode.fromWire(data['mode']),
      updatedAt: readDate(data['updatedAt']) ?? DateTime.now(),
      preview: (data['lastMessagePreview'] as String?) ?? '',
      messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
    );
  }

  static ChatMessage _messageFrom(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    return ChatMessage(
      id: d.id,
      text: (data['content'] as String?) ?? '',
      isUser: data['role'] == 'user',
      sentAt: readDate(data['createdAt']) ?? DateTime.now(),
      index: (data['index'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Calls the authenticated `sendAlexMessage` function. No API keys here.
class CloudAlexService implements AiChatService {
  CloudAlexService(this._functions);
  final FirebaseFunctions _functions;

  @override
  Future<AlexReply> send({
    required String conversationId,
    required String clientMessageId,
    required String text,
    required AlexMode mode,
  }) async {
    try {
      final result = await _functions
          .backendCallable(
            'sendAlexMessage',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
          )
          .call<Map<String, dynamic>>({
            'conversationId': conversationId,
            'clientMessageId': clientMessageId,
            'text': text,
            'mode': mode.wire,
          });
      final data = Map<String, dynamic>.from(result.data);
      return AlexReply(
        conversationId: data['conversationId'] as String,
        title: (data['title'] as String?) ?? 'New conversation',
        mode: AlexMode.fromWire(data['mode']),
        userMessage: _message(data['userMessage'], isUser: true),
        assistantMessage: _message(data['assistantMessage'], isUser: false),
      );
    } on FirebaseFunctionsException catch (e) {
      throw AiServiceException(
        _friendly(e),
        offline: e.code == 'unavailable' && e.message == null,
      );
    } on TimeoutException {
      throw const AiServiceException(
        "Alex is taking too long to reply. Please try again.",
      );
    }
  }

  static ChatMessage _message(Object? raw, {required bool isUser}) {
    final m = Map<String, dynamic>.from(raw as Map);
    return ChatMessage(
      id: m['id'] as String,
      text: (m['content'] as String?) ?? '',
      isUser: isUser,
      sentAt: readDate(m['createdAt']) ?? DateTime.now(),
      index: (m['index'] as num?)?.toInt() ?? 0,
    );
  }

  static String _friendly(FirebaseFunctionsException e) {
    switch (e.code) {
      case 'unauthenticated':
        return 'Please sign in again to keep chatting.';
      case 'resource-exhausted':
      case 'unavailable':
        return e.message ??
            "Couldn't reach Alex. Check your connection and try again.";
      case 'invalid-argument':
        return e.message ?? "That message couldn't be sent.";
      case 'deadline-exceeded':
        return 'Alex is taking too long to reply. Please try again.';
      default:
        return "Couldn't reach Alex. Check your connection and try again.";
    }
  }
}

/// users/{uid}/settings/preferences
class FirestoreSettingsRepository implements SettingsRepository {
  FirestoreSettingsRepository(this._session);
  final FirebaseSession _session;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _session.collection('settings').doc('preferences');

  @override
  Future<Map<String, Object?>?> load() async => (await _doc.get()).data();

  @override
  Future<void> save(Map<String, Object?> values) => FirebaseSession.commit(
    _doc.set({...values, 'updatedAt': FieldValue.serverTimestamp()}),
  );
}

class CloudAccountDataService implements AccountDataService {
  CloudAccountDataService(this._functions);
  final FirebaseFunctions _functions;

  @override
  Future<void> deleteAllContent() async {
    await _functions
        .backendCallable(
          'deleteMyData',
          options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
        )
        .call<Object?>({'scope': 'content'});
  }
}
