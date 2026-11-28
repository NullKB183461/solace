import '../../core/constants/app_config.dart';
import '../models/chat_message.dart';
import 'ai_chat_service.dart';

/// Scripted replies for the frontend-only build. This is NOT an AI model and
/// its messages are not advice; the chat UI says so. Replace it with a real
/// implementation of [AiChatService] when a backend is ready.
class MockAiChatService implements AiChatService {
  MockAiChatService({
    this.latency = AppConfig.mockAiLatency,
    this.shouldFail = false,
  });

  final Duration latency;
  final bool shouldFail;

  static const _crisisWords = [
    'suicide',
    'kill myself',
    'end my life',
    'hurt myself',
    'self harm',
    'self-harm',
  ];

  static const _crisisReply =
      "I'm really glad you told me. I'm only a preview with scripted replies, so I can't give you the "
      "support you deserve right now. If you might be in danger, please contact your local emergency "
      "number or a crisis line, or tell someone you trust how you're feeling. You don't have to carry this alone.";

  static const _topics = <List<String>, List<String>>{
    ['anxious', 'anxiety', 'worried', 'nervous', 'panic', 'stress']: [
      "That sounds like a lot to hold. What feels loudest in your mind right now?",
      "Thank you for naming it. If you could set one worry down for tonight, which would it be?",
      "Sometimes writing the worries out as plain sentences makes them a little smaller. Would you like to try that in your journal?",
    ],
    ['sad', 'down', 'lonely', 'cry', 'empty', 'low']: [
      "I'm sorry it feels heavy. You don't have to explain it perfectly. What has today been like?",
      "Feeling low can be exhausting in a quiet way. Is there anything small that feels even a little comforting right now?",
      "I'm here with you. Would it help to tell me about the moment today when it felt heaviest?",
    ],
    ['tired', 'exhausted', 'burnout', 'drained', 'sleep']: [
      "It sounds like you've been running on empty. What would rest look like for you tonight, even a small version of it?",
      "Being tired can make everything feel bigger. Is it more your body, your mind, or both?",
      "Maybe tonight is a good night to lower the bar. What's one thing you could let go of until tomorrow?",
    ],
    ['happy', 'great', 'excited', 'proud', 'good', 'amazing']: [
      "I love hearing that. What part of it do you most want to remember?",
      "That's wonderful. Who or what helped make it feel this way?",
      "Let's hold onto it. Would you like to write a short journal entry so you can revisit this feeling later?",
    ],
    ['grateful', 'thankful', 'gratitude', 'blessed']: [
      "Gratitude can be such a soft place to rest. What's one small thing you appreciated today?",
      "That's lovely. Is there someone you'd like to thank, even just in your journal?",
      "Noticing what we're grateful for can change how a day feels. What else comes to mind?",
    ],
    ['angry', 'frustrated', 'annoyed', 'upset', 'mad']: [
      "That sounds really frustrating. What happened, in your own words?",
      "It makes sense to feel that way if something mattered to you. What do you wish had gone differently?",
      "Would it help to write the unfiltered version first, just for you, and see how it feels afterwards?",
    ],
  };

  static const _general = [
    "I'm listening. Tell me more about what's on your mind.",
    "Thank you for sharing that. How are you feeling as you say it out loud?",
    "That sounds important. What do you think is underneath it?",
    "I'm here. Would you like to reflect on this together, or just talk it through?",
  ];

  /// Whole-word match, so "slow" does not count as "low".
  static bool _hasWord(String text, String word) =>
      RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(text);

  @override
  Future<String> reply({
    required List<ChatMessage> history,
    required String message,
  }) async {
    await Future<void>.delayed(latency);
    if (shouldFail) {
      throw const AiServiceException('The companion preview is unavailable.');
    }

    final text = message.toLowerCase();
    if (_crisisWords.any(text.contains)) return _crisisReply;

    final turn = history.where((m) => !m.isUser).length;
    for (final entry in _topics.entries) {
      if (entry.key.any((word) => _hasWord(text, word))) {
        return entry.value[turn % entry.value.length];
      }
    }
    return _general[turn % _general.length];
  }
}
