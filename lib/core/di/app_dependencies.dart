import '../../data/data.dart';
import '../../data/datasources/local_datasources.dart';
import '../../data/repositories/mock/mock_repositories.dart';
import '../../data/services/mock_ai_chat_service.dart';

/// Single place that decides which implementations the app uses.
/// To connect a backend, build an `AppDependencies.remote()` here that returns
/// real repositories and an AI service; no screen needs to change.
class AppDependencies {
  const AppDependencies({
    required this.auth,
    required this.journal,
    required this.mood,
    required this.chat,
    required this.ai,
  });

  final AuthRepository auth;
  final JournalRepository journal;
  final MoodRepository mood;
  final ChatRepository chat;
  final AiChatService ai;

  factory AppDependencies.mock() => AppDependencies(
    auth: MockAuthRepository(LocalAuthDataSource()),
    journal: MockJournalRepository(LocalJournalDataSource()),
    mood: MockMoodRepository(LocalMoodDataSource()),
    chat: MockChatRepository(LocalChatDataSource()),
    ai: MockAiChatService(),
  );
}
