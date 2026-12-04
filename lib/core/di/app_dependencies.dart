import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../data/data.dart';
import '../../data/firebase/firebase_auth_repository.dart';
import '../../data/firebase/firebase_chat.dart';
import '../../data/firebase/firebase_memories.dart';
import '../../data/firebase/firebase_quote_repository.dart';
import '../../data/firebase/firebase_session.dart';
import '../../data/firebase/firestore_entry_repositories.dart';
import '../../data/firebase/firestore_insight_repository.dart';
import '../../data/services/file_saver.dart';
import '../../data/services/notification_service.dart';
import '../constants/app_config.dart';

/// Single place that decides which implementations the app uses.
class AppDependencies {
  const AppDependencies({
    required this.auth,
    required this.journal,
    required this.journalDrafts,
    required this.mood,
    required this.chat,
    required this.ai,
    required this.quotes,
    required this.settings,
    required this.accountData,
    required this.insights,
    required this.notifications,
    required this.memories,
    required this.fileSaver,
  });

  final AuthRepository auth;
  final JournalRepository journal;

  /// Unsaved journal writing, kept on this device per user.
  final JournalDraftStore journalDrafts;
  final MoodRepository mood;
  final ChatRepository chat;
  final AiChatService ai;
  final QuoteRepository quotes;
  final SettingsRepository settings;
  final AccountDataService accountData;
  final InsightRepository insights;
  final NotificationService notifications;

  /// What Alex remembers (read, correct, delete).
  final MemoryRepository memories;

  /// Saves exports where the user chooses.
  final FileSaver fileSaver;

  /// Real Firebase Auth, Firestore and Cloud Functions. Private API keys
  /// live only in the backend; the app calls authenticated functions.
  factory AppDependencies.firebase() {
    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;
    final functions = FirebaseFunctions.instanceFor(
      region: AppConfig.functionsRegion,
    );

    if (AppConfig.useEmulators) {
      final host = AppConfig.emulatorHost;
      auth.useAuthEmulator(host, 9099);
      db.useFirestoreEmulator(host, 8080);
      functions.useFunctionsEmulator(host, 5001);
    }

    final session = FirebaseSession(auth, db);
    return AppDependencies(
      auth: FirebaseAuthRepository(session, functions),
      journal: FirestoreJournalRepository(session),
      journalDrafts: JournalDraftStore(userId: () => auth.currentUser?.uid),
      mood: FirestoreMoodRepository(session),
      chat: FirestoreChatRepository(session, functions),
      ai: CloudAlexService(functions),
      quotes: FirebaseQuoteRepository(session, functions),
      settings: FirestoreSettingsRepository(session),
      accountData: CloudAccountDataService(functions, session),
      insights: FirestoreInsightRepository(session, functions),
      notifications: NotificationService(),
      memories: FirestoreMemoryRepository(session, functions),
      fileSaver: PlatformFileSaver(),
    );
  }
}
