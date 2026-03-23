class ConsultarNumeroResult {
  final bool disponivel;
  final List<String> semelhantes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ConsultarNumeroResult({
    required this.disponivel,
    required this.semelhantes,
    required this.createdAt,
    required this.updatedAt,
  });

  ConsultarNumeroResult copyWith({
    bool? disponivel,
    List<String>? semelhantes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ConsultarNumeroResult(
      disponivel: disponivel ?? this.disponivel,
      semelhantes: semelhantes ?? this.semelhantes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'disponivel': disponivel,
      'semelhantes': semelhantes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static ConsultarNumeroResult fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final rawSemelhantes = json['semelhantes'];
    final semelhantes = <String>[];
    if (rawSemelhantes is List) {
      for (final s in rawSemelhantes) {
        if (s != null) semelhantes.add(s.toString());
      }
    }

    return ConsultarNumeroResult(
      disponivel: (json['disponivel'] ?? false) as bool,
      semelhantes: semelhantes,
      createdAt: _parseDate(json['createdAt']) ?? now,
      updatedAt: _parseDate(json['updatedAt']) ?? now,
    );
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw == null) return null;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }
}
