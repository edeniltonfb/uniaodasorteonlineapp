import 'dart:convert';

class Rifa {
  final int id;
  final String dataSorteioFormatada;
  final String tipo;
  final String descricao;
  final String situacao;
  final DateTime createdAt;
  final DateTime updatedAt;
  final double valorAposta;

  const Rifa({
    required this.id,
    required this.dataSorteioFormatada,
    required this.tipo,
    required this.descricao,
    required this.situacao,
    required this.createdAt,
    required this.updatedAt,
    required this.valorAposta,
  });

  Rifa copyWith({
    int? id,
    String? dataSorteioFormatada,
    String? tipo,
    String? descricao,
    String? situacao,
    DateTime? createdAt,
    DateTime? updatedAt,
    double? valorAposta,
  }) {
    return Rifa(
      id: id ?? this.id,
      dataSorteioFormatada: dataSorteioFormatada ?? this.dataSorteioFormatada,
      tipo: tipo ?? this.tipo,
      descricao: descricao ?? this.descricao,
      situacao: situacao ?? this.situacao,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      valorAposta: valorAposta ?? this.valorAposta,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dataSorteioFormatada': dataSorteioFormatada,
      'tipo': tipo,
      'descricao': descricao,
      'situacao': situacao,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static Rifa fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return Rifa(
      id: (json['id'] as num).toInt(),
      dataSorteioFormatada: (json['dataSorteioFormatada'] ?? '') as String,
      tipo: (json['tipo'] ?? '') as String,
      descricao: (json['descricao'] ?? '') as String,
      situacao: (json['situacao'] ?? '') as String,
      createdAt: _parseDate(json['createdAt']) ?? now,
      updatedAt: _parseDate(json['updatedAt']) ?? now,
      valorAposta: (json['valorAposta'] as num).toDouble(),
    );
  }

  String toStorageString() => jsonEncode(toJson());

  static Rifa? fromStorageString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return Rifa.fromJson(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw == null) return null;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }
}
