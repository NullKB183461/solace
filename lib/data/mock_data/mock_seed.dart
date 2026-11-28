import 'dart:math';

import '../../core/constants/app_config.dart';
import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../models/journal_entry.dart';
import '../models/mood.dart';
import '../models/mood_entry.dart';

/// Sample data for the frontend-only build. Nothing here is real user data.
class MockSeed {
  static const demoEmail = AppConfig.demoEmail;
  static const demoPassword = AppConfig.demoPassword;

  static AppUser demoUser() => AppUser(
    id: 'user_demo',
    name: 'Maya Rivera',
    email: demoEmail,
    joinedAt: DateTime.now().subtract(const Duration(days: 42)),
    bio: 'Finding quiet moments in busy days.',
  );

  static DateTime _at(int daysAgo, int hour, int minute) {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    ).subtract(Duration(days: daysAgo));
  }

  static JournalEntry _entry(
    String id,
    int daysAgo,
    int hour,
    String title,
    String content, {
    Mood? mood,
    String category = 'Reflection',
    List<String> tags = const [],
  }) {
    final at = _at(daysAgo, hour, 12);
    return JournalEntry(
      id: id,
      title: title,
      content: content,
      createdAt: at,
      updatedAt: at,
      mood: mood,
      category: category,
      tags: tags,
    );
  }

  static List<JournalEntry> journalEntries() => [
    _entry(
      'j1',
      0,
      8,
      'A slow, warm morning',
      'I woke up before my alarm and just lay there for a while, listening to the rain. '
          'Made tea, sat by the window, and let myself not rush. I want more mornings like this. '
          'Today I will try to keep one small pocket of quiet, even if the rest of the day gets loud.',
      mood: Mood.calm,
      category: 'Reflection',
      tags: ['rest', 'self-care'],
    ),
    _entry(
      'j2',
      1,
      21,
      'Things I am grateful for',
      'My sister called just to check in. The bus was on time. The neighbour left a note thanking me '
          'for watering her plants. None of it is big, but together it felt like being held.',
      mood: Mood.joyful,
      category: 'Gratitude',
      tags: ['grateful', 'family'],
    ),
    _entry(
      'j3',
      2,
      19,
      'Too many tabs open in my head',
      'Work felt like a pile of tiny fires today. I kept switching between tasks and finished none. '
          'Writing it down helps: the list is shorter than it feels. Tomorrow I will pick one thing first.',
      mood: Mood.stressed,
      category: 'Work',
      tags: ['goals'],
    ),
    _entry(
      'j4',
      4,
      22,
      'A strange, lovely dream',
      'I was walking through a library built inside a cloud. Every book was blank until I touched it, '
          'then it filled with whatever I was feeling. I woke up smiling and a little teary.',
      mood: Mood.okay,
      category: 'Dreams',
      tags: ['nature'],
    ),
    _entry(
      'j5',
      5,
      18,
      'Coffee with an old friend',
      'We talked for three hours and it felt like no time had passed. I forgot how much I miss being '
          'understood without having to explain myself.',
      mood: Mood.joyful,
      category: 'Relationships',
      tags: ['friends', 'grateful'],
    ),
    _entry(
      'j6',
      7,
      20,
      'Heavy evening',
      'I do not know why today felt so low. Nothing went wrong, exactly. Maybe I am just tired. '
          'I am going to be gentle with myself and go to bed early.',
      mood: Mood.low,
      category: 'Health',
      tags: ['rest'],
    ),
    _entry(
      'j7',
      9,
      9,
      'A walk by the water',
      'The light on the water made everything look soft. I walked without headphones and noticed '
          'things: a heron, a kid chasing pigeons, my own slow breathing.',
      mood: Mood.calm,
      category: 'Reflection',
      tags: ['nature', 'self-care'],
    ),
    _entry(
      'j8',
      12,
      20,
      'Small goals for the month',
      'Three things: sleep before midnight, one walk a day, and write here on the hard days too, '
          'not only the easy ones.',
      mood: Mood.okay,
      category: 'Reflection',
      tags: ['goals', 'growth'],
    ),
    _entry(
      'j9',
      15,
      21,
      'Proud of myself',
      'I finally sent the email I had been avoiding for a week. It took two minutes. '
          'The dread was so much bigger than the task.',
      mood: Mood.joyful,
      category: 'Work',
      tags: ['growth'],
    ),
    _entry(
      'j10',
      19,
      17,
      'Feeling a bit lonely',
      'The apartment was very quiet tonight. I put on music and cooked something nice anyway. '
          'Being alone and being lonely are not the same, and I am learning the difference.',
      mood: Mood.low,
      category: 'Relationships',
      tags: ['self-care'],
    ),
  ];

  static List<MoodEntry> moodEntries() {
    final rnd = Random(7);
    final out = <MoodEntry>[];
    const emotionsFor = {
      Mood.joyful: ['Grateful', 'Excited', 'Loved'],
      Mood.calm: ['Peaceful', 'Content', 'Relaxed'],
      Mood.okay: ['Focused', 'Curious'],
      Mood.low: ['Tired', 'Lonely', 'Sad'],
      Mood.stressed: ['Anxious', 'Overwhelmed', 'Frustrated'],
    };
    // Start at 1: today is left empty so the dashboard can prompt a check-in.
    for (var i = 1; i < 40; i++) {
      if (i % 7 == 5) continue; // a few quiet days
      final roll = rnd.nextDouble();
      final mood = roll < 0.22
          ? Mood.joyful
          : roll < 0.56
          ? Mood.calm
          : roll < 0.78
          ? Mood.okay
          : roll < 0.92
          ? Mood.low
          : Mood.stressed;
      final pool = emotionsFor[mood]!;
      out.add(
        MoodEntry(
          id: 'm$i',
          mood: mood,
          date: _at(i, 20, 15),
          emotions: [pool[rnd.nextInt(pool.length)]],
          note: i % 4 == 0 ? 'Checked in before bed.' : '',
        ),
      );
    }
    return out;
  }

  static List<ChatSession> chatSessions() {
    ChatMessage m(String id, String text, bool user, DateTime at) =>
        ChatMessage(id: id, text: text, isUser: user, sentAt: at);
    final t1 = _at(3, 21, 5);
    final t2 = _at(9, 19, 40);
    return [
      ChatSession(
        id: 's1',
        title: 'Winding down after work',
        updatedAt: t1,
        messages: [
          m('s1a', 'I cannot switch my brain off after work.', true, t1),
          m(
            's1b',
            'That sounds tiring. When your mind keeps going, what tends to be loudest: tasks, worries, or something else?',
            false,
            t1.add(const Duration(minutes: 1)),
          ),
          m(
            's1c',
            'Mostly tasks I forgot to finish.',
            true,
            t1.add(const Duration(minutes: 2)),
          ),
          m(
            's1d',
            'Sometimes writing the unfinished things down can let them rest for the night. Would you like to try listing them here?',
            false,
            t1.add(const Duration(minutes: 3)),
          ),
        ],
      ),
      ChatSession(
        id: 's2',
        title: 'A good day to remember',
        updatedAt: t2,
        messages: [
          m('s2a', 'Today was actually really good!', true, t2),
          m(
            's2b',
            "I'm glad to hear that. What made it feel good?",
            false,
            t2.add(const Duration(minutes: 1)),
          ),
        ],
      ),
    ];
  }
}
