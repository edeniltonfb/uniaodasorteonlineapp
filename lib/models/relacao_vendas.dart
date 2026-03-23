import 'dart:convert';

import 'package:unio_da_sorte/models/venda.dart';

class RelacaoVendas {
  final String dataRifa;
  final String titulo;
  final String? imageUrl;
  final double arrecadacao;
  final double comissao;
  final List<Venda> vendas;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RelacaoVendas({
    required this.dataRifa,
    required this.titulo,
    required this.imageUrl,
    required this.arrecadacao,
    required this.comissao,
    required this.vendas,
    required this.createdAt,
    required this.updatedAt,
  });

  RelacaoVendas copyWith({
    String? dataRifa,
    String? titulo,
    String? imageUrl,
    double? arrecadacao,
    double? comissao,
    List<Venda>? vendas,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RelacaoVendas(
      dataRifa: dataRifa ?? this.dataRifa,
      titulo: titulo ?? this.titulo,
      imageUrl: imageUrl ?? this.imageUrl,
      arrecadacao: arrecadacao ?? this.arrecadacao,
      comissao: comissao ?? this.comissao,
      vendas: vendas ?? this.vendas,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'dataRifa': dataRifa,
      'titulo': titulo,
      'imageUrl': imageUrl,
      'arrecadacao': arrecadacao,
      'comissao': comissao,
      'vendas': vendas.map((v) => v.toJson()).toList(growable: false),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static RelacaoVendas fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final rawVendas = json['vendas'];
    final vendas = <Venda>[];

    if (rawVendas is List) {
      for (final item in rawVendas) {
        if (item is Map<String, dynamic>) {
          try {
            vendas.add(Venda.fromJson(item));
          } catch (_) {
            // Skip invalid items
          }
        }
      }
    }

    return RelacaoVendas(
      dataRifa: (json['dataRifa'] ?? '') as String,
      titulo: (json['titulo'] ?? '') as String,
      imageUrl: (json['imageUrl'] as String?)?.trim().isEmpty == true ? null : json['imageUrl'] as String?,
      arrecadacao: _asDouble(json['arrecadacao']),
      comissao: _asDouble(json['comissao']),
      vendas: vendas,
      createdAt: _parseDate(json['createdAt']) ?? now,
      updatedAt: _parseDate(json['updatedAt']) ?? now,
    );
  }

  String toStorageString() => jsonEncode(toJson());

  static RelacaoVendas? fromStorageString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return RelacaoVendas.fromJson(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  static double _asDouble(Object? raw) {
    if (raw is double) return raw;
    if (raw is int) return raw.toDouble();
    if (raw is num) return raw.toDouble();
    if (raw is String) {
      final normalized = raw.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(normalized) ?? 0;
    }
    return 0;
  }

  static DateTime? _parseDate(Object? raw) {
    if (raw == null) return null;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }
}
