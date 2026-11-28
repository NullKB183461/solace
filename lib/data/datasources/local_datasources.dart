import '../mock_data/mock_seed.dart';
import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../models/journal_entry.dart';
import '../models/mood_entry.dart';

/// In-memory stand-ins for a database or remote API. A real data source would
/// expose the same kind of methods but talk to a server or local database.
class LocalJournalDataSource {
  final List<JournalEntry> _items = MockSeed.journalEntries();

  List<JournalEntry> all() => List.unmodifiable(_items);

  void upsert(JournalEntry entry) {
    final i = _items.indexWhere((e) => e.id == entry.id);
    if (i == -1) {
      _items.add(entry);
    } else {
      _items[i] = entry;
    }
  }

  void remove(String id) => _items.removeWhere((e) => e.id == id);
  void clear() => _items.clear();
}

class LocalMoodDataSource {
  final List<MoodEntry> _items = MockSeed.moodEntries();

  List<MoodEntry> all() => List.unmodifiable(_items);

  void upsert(MoodEntry entry) {
    final i = _items.indexWhere((e) => e.id == entry.id);
    if (i == -1) {
      _items.add(entry);
    } else {
      _items[i] = entry;
    }
  }

  void remove(String id) => _items.removeWhere((e) => e.id == id);
  void clear() => _items.clear();
}

class LocalChatDataSource {
  final List<ChatSession> _items = MockSeed.chatSessions();

  List<ChatSession> all() => List.unmodifiable(_items);

  void upsert(ChatSession session) {
    final i = _items.indexWhere((e) => e.id == session.id);
    if (i == -1) {
      _items.add(session);
    } else {
      _items[i] = session;
    }
  }

  void remove(String id) => _items.removeWhere((e) => e.id == id);
  void clear() => _items.clear();
}

class LocalAccount {
  LocalAccount(this.user, this.password);
  AppUser user;
  String password;
}

class LocalAuthDataSource {
  LocalAuthDataSource() {
    final demo = MockSeed.demoUser();
    accounts[demo.email.toLowerCase()] = LocalAccount(
      demo,
      MockSeed.demoPassword,
    );
  }

  final Map<String, LocalAccount> accounts = {};
  LocalAccount? current;
}
