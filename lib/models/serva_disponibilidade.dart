import 'package:flutter/foundation.dart';

@immutable
class ServaDisponibilidadeItem {
  final String numero;
  final int rifaModeloId;
  final String rifaModeloEmpresa;
  final String rifaModeloDescricao;
  final bool disponivel;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ServaDisponibilidadeItem({
    required this.numero,
    required this.rifaModeloId,
    required this.rifaModeloEmpresa,
    required this.rifaModeloDescricao,
    required this.disponivel,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ServaDisponibilidadeItem.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return ServaDisponibilidadeItem(
      numero: (json['numero'] ?? '') as String,
      rifaModeloId: (json['rifaModeloId'] ?? 0) as int,
      rifaModeloEmpresa: (json['rifaModeloEmresa'] ?? json['rifaModeloEmpresa'] ?? '') as String,
      rifaModeloDescricao: (json['rifaModeloDescricao'] ?? '') as String,
      disponivel: (json['disponivel'] ?? false) as bool,
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toJson() => {
        'numero': numero,
        'rifaModeloId': rifaModeloId,
        'rifaModeloEmpresa': rifaModeloEmpresa,
        'rifaModeloDescricao': rifaModeloDescricao,
        'disponivel': disponivel,
      };

  ServaDisponibilidadeItem copyWith({
    String? numero,
    int? rifaModeloId,
    String? rifaModeloEmpresa,
    String? rifaModeloDescricao,
    bool? disponivel,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ServaDisponibilidadeItem(
      numero: numero ?? this.numero,
      rifaModeloId: rifaModeloId ?? this.rifaModeloId,
      rifaModeloEmpresa: rifaModeloEmpresa ?? this.rifaModeloEmpresa,
      rifaModeloDescricao: rifaModeloDescricao ?? this.rifaModeloDescricao,
      disponivel: disponivel ?? this.disponivel,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
