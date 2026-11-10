import '../../../core/constants/app_config.dart';
import '../../../core/utils/ids.dart';
import '../../datasources/local_datasources.dart';
import '../../models/app_user.dart';
import '../../models/chat_message.dart';
import '../../models/journal_entry.dart';
import '../../models/mood_entry.dart';
import '../auth_repository.dart';
import '../chat_repository.dart';
import '../journal_repository.dart';
import '../mood_repository.dart';

Future<void> _wait([Duration d = AppConfig.mockLatency]) =>
    Future<void>.delayed(d);
const _quick = Duration(milliseconds: 450);

class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._source);
  final LocalAuthDataSource _source;

  @override
  Future<AppUser?> currentUser() async {
    await _wait(const Duration(milliseconds: 150));
    return _source.current?.user;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    await _wait();
    final account = _source.accounts[email.trim().toLowerCase()];
    if (account == null || account.password != password) {
      throw const AuthException('Incorrect email or password.');
    }
    _source.current = account;
    return account.user;
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _wait();
    final key = email.trim().toLowerCase();
    if (_source.accounts.containsKey(key)) {
      throw const AuthException('An account with that email already exists.');
    }
    final user = AppUser(
      id: newId(),
      name: name.trim(),
      email: email.trim(),
      joinedAt: DateTime.now(),
    );
    final account = LocalAccount(user, password);
    _source.accounts[key] = account;
    _source.current = account;
    return user;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    // Always succeeds so the response never reveals which emails exist.
    await _wait();
  }

  @override
  Future<AppUser> updateProfile({String? name, String? bio}) async {
    await _wait(_quick);
    final account = _source.current;
    if (account == null) throw const AuthException('You are signed out.');
    account.user = account.user.copyWith(name: name, bio: bio);
    return account.user;
  }

  @override
  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    await _wait(_quick);
    final account = _source.current;
    if (account == null) throw const AuthException('You are signed out.');
    if (account.password != current) {
      throw const AuthException('Your current password is incorrect.');
    }
    account.password = next;
  }

  @override
  Future<void> signOut() async {
    await _wait(const Duration(milliseconds: 250));
    _source.current = null;
  }

  @override
  Future<void> deleteAccount() async {
    await _wait();
    final account = _source.current;
    if (account != null)
      _source.accounts.remove(account.user.email.toLowerCase());
    _source.current = null;
  }
}

class MockJournalRepository implements JournalRepository {
  MockJournalRepository(this._source);
  final LocalJournalDataSource _source;

  @override
  Future<List<JournalEntry>> getEntries() async {
    await _wait();
    final list = _source.all().toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<JournalEntry> save(JournalEntry entry) async {
    await _wait(_quick);
    _source.upsert(entry);
    return entry;
  }

  @override
  Future<void> delete(String id) async {
    await _wait(_quick);
    _source.remove(id);
  }

  @override
  Future<void> clear() async {
    await _wait(_quick);
    _source.clear();
  }
}

class MockMoodRepository implements MoodRepository {
  MockMoodRepository(this._source);
  final LocalMoodDataSource _source;

  @override
  Future<List<MoodEntry>> getEntries() async {
    await _wait();
    final list = _source.all().toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  @override
  Future<MoodEntry> save(MoodEntry entry) async {
    await _wait(_quick);
    _source.upsert(entry);
    return entry;
  }

  @override
  Future<void> delete(String id) async {
    await _wait(_quick);
    _source.remove(id);
  }

  @override
  Future<void> clear() async {
    await _wait(_quick);
    _source.clear();
  }
}

class MockChatRepository implements ChatRepository {
  MockChatRepository(this._source);
  final LocalChatDataSource _source;

  @override
  Future<List<ChatSession>> getSessions() async {
    await _wait(const Duration(milliseconds: 700));
    final list = _source.all().toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Future<ChatSession> saveSession(ChatSession session) async {
    _source.upsert(session);
    return session;
  }

  @override
  Future<void> deleteSession(String id) async {
    await _wait(const Duration(milliseconds: 250));
    _source.remove(id);
  }

  @override
  Future<void> clear() async {
    _source.clear();
  }
}
