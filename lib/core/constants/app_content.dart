/// Static copy used across the app (prompts, categories, suggestions).
class AppContent {
  static const reflectionPrompts = <String>[
    'What is one small moment from today that you want to remember?',
    'What did you need most today, and did you get it?',
    'Write about something that made you feel safe recently.',
    'What are you carrying that you could set down for a little while?',
    'Describe a moment this week when you felt proud of yourself.',
    'What would you say to a friend who felt the way you do right now?',
    'What is one thing you are looking forward to?',
    'Which part of today felt the most like you?',
    'What are three small things you are grateful for right now?',
    'If today had a colour and a weather, what would they be?',
  ];

  static const quotes = <String>[
    'Be gentle with yourself. You are doing the best you can.',
    'Rest is part of the work.',
    'Small steps still move you forward.',
    'You do not have to figure it all out tonight.',
    'Feelings are visitors. Let them come and go.',
  ];

  static const journalCategories = <String>[
    'Reflection',
    'Gratitude',
    'Dreams',
    'Relationships',
    'Work',
    'Health',
  ];

  static const suggestedTags = <String>[
    'grateful',
    'family',
    'self-care',
    'goals',
    'rest',
    'friends',
    'growth',
    'nature',
  ];

  /// Emotion words grouped into categories for mood logging.
  static const emotionCategories = <String, List<String>>{
    'Uplifting': ['Grateful', 'Hopeful', 'Proud', 'Excited', 'Loved'],
    'Steady': ['Peaceful', 'Content', 'Focused', 'Curious', 'Relaxed'],
    'Heavy': ['Anxious', 'Tired', 'Lonely', 'Overwhelmed', 'Sad', 'Frustrated'],
  };

  static const chatSuggestions = <String>[
    'I had a rough day',
    'Help me reflect on my week',
    "I'm feeling anxious",
    'I want to practice gratitude',
    "I can't sleep",
  ];
}
