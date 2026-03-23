import 'dart:convert';

class User {
  final int userId;
  final String name;
  final String token;
  final String profile;
  final bool senhaAlterada;
  final bool validado;
  final DateTime createdAt;
  final DateTime updatedAt;

  const User({
    required this.userId,
    required this.name,
    required this.token,
    required this.profile,
    required this.senhaAlterada,
    required this.validado,
    required this.createdAt,
    required this.updatedAt,
  });

  User copyWith({
    int? userId,
    String? name,
    String? token,
    String? profile,
    bool? senhaAlterada,
    bool? validado,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => User(
    userId: userId ?? this.userId,
    name: name ?? this.name,
    token: token ?? this.token,
    profile: profile ?? this.profile,
    senhaAlterada: senhaAlterada ?? this.senhaAlterada,
    validado: validado ?? this.validado,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'token': token,
    'profile': profile,
    'senhaAlterada': senhaAlterada,
    'validado': validado,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  static User fromJson(Map<String, dynamic> json) {
    final createdAtRaw = json['createdAt'];
    final updatedAtRaw = json['updatedAt'];
    return User(
      userId: (json['userId'] as num).toInt(),
      name: (json['name'] ?? '') as String,
      token: (json['token'] ?? '') as String,
      profile: (json['profile'] ?? '') as String,
      senhaAlterada: (json['senhaAlterada'] ?? false) as bool,
      validado: (json['validado'] ?? true) as bool,
      createdAt: createdAtRaw is String && createdAtRaw.isNotEmpty ? DateTime.parse(createdAtRaw) : DateTime.now(),
      updatedAt: updatedAtRaw is String && updatedAtRaw.isNotEmpty ? DateTime.parse(updatedAtRaw) : DateTime.now(),
    );
  }

  String toStorageString() => jsonEncode(toJson());

  static User? fromStorageString(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    try {
      return fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
