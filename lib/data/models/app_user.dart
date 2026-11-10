class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.joinedAt,
    this.bio = '',
  });

  final String id;
  final String name;
  final String email;
  final DateTime joinedAt;
  final String bio;

  String get firstName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? 'friend' : trimmed.split(' ').first;
  }

  String get initial {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }

  AppUser copyWith({String? name, String? email, String? bio}) => AppUser(
    id: id,
    name: name ?? this.name,
    email: email ?? this.email,
    joinedAt: joinedAt,
    bio: bio ?? this.bio,
  );
}
