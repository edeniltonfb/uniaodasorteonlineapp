import 'dart:convert';

class Venda {
  final int vendaOnlineId;
  final String cliente;
  final String telefone;
  final bool cancelada;
  final List<String> numeros;
  final double valor;
  final String statusVenda;
  final String statusImpressao;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Venda({
    required this.vendaOnlineId,
    required this.cliente,
    required this.telefone,
    required this.cancelada,
    required this.numeros,
    required this.valor,
    required this.statusVenda,
    required this.statusImpressao,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get canCancel => statusVenda.toUpperCase() == 'A';
  bool get canSolicitarReimpressao => statusImpressao.toUpperCase() == 'I';
  bool get canReimprimir => statusImpressao.toUpperCase() == 'A';

  String get statusVendaLabel {
    switch (statusVenda.toUpperCase()) {
      case 'A':
        return 'Ativo';
      case 'C':
        return 'Cancelado';
      case 'S':
        return 'Serva não impressa';
      case 'I':
        return 'Serva impressa';
      case 'D':
        return 'Venda digital';
      default:
        return statusVenda.isEmpty ? '—' : statusVenda;
    }
  }

  String get statusImpressaoLabel {
    switch (statusImpressao.toUpperCase()) {
      case 'I':
        return 'Impresso';
      case 'S':
        return 'Reimpressão solicitada';
      case 'A':
        return 'Reimpressão autorizada';
      default:
        return statusImpressao.isEmpty ? '—' : statusImpressao;
    }
  }

  Venda copyWith({
    int? vendaOnlineId,
    String? cliente,
    String? telefone,
    bool? cancelada,
    List<String>? numeros,
    double? valor,
    String? statusVenda,
    String? statusImpressao,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Venda(
      vendaOnlineId: vendaOnlineId ?? this.vendaOnlineId,
      cliente: cliente ?? this.cliente,
      telefone: telefone ?? this.telefone,
      cancelada: cancelada ?? this.cancelada,
      numeros: numeros ?? this.numeros,
      valor: valor ?? this.valor,
      statusVenda: statusVenda ?? this.statusVenda,
      statusImpressao: statusImpressao ?? this.statusImpressao,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vendaOnlineId': vendaOnlineId,
      'cliente': cliente,
      'telefone': telefone,
      'cancelada': cancelada,
      'numeros': numeros,
      'valor': valor,
      'statusVenda': statusVenda,
      'statusImpressao': statusImpressao,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static Venda fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return Venda(
      vendaOnlineId: _asInt(json['vendaOnlineId']),
      cliente: (json['cliente'] ?? '') as String,
      telefone: (json['telefone'] ?? '') as String,
      cancelada: (json['cancelada'] ?? false) as bool,
      numeros: _parseNumeros(json['numeros']),
      valor: _asDouble(json['valor']),
      statusVenda: (json['statusVenda'] ?? '') as String,
      statusImpressao: (json['statusImpressao'] ?? '') as String,
      createdAt: _parseDate(json['createdAt']) ?? now,
      updatedAt: _parseDate(json['updatedAt']) ?? now,
    );
  }

  String toStorageString() => jsonEncode(toJson());

  static Venda? fromStorageString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return Venda.fromJson(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  static List<String> _parseNumeros(Object? raw) {
    if (raw == null) return const [];
    if (raw is List) {
      return raw.whereType<Object?>().map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList(growable: false);
    }
    if (raw is String) {
      // Backend pode mandar algo como: "6545,6477,1544" ou "6545 6477".
      final cleaned = raw.replaceAll('[', '').replaceAll(']', '').replaceAll('"', '').trim();
      if (cleaned.isEmpty) return const [];
      final split = cleaned.split(RegExp(r'[\s,;]+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList(growable: false);
      return split;
    }
    return [raw.toString()];
  }

  static int _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? 0;
    return 0;
  }

  static double _asDouble(Object? raw) {
    if (raw is double) return raw;
    if (raw is int) return raw.toDouble();
    if (raw is num) return raw.toDouble();
    if (raw is String) {
      // Aceitar vírgula como separador decimal.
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
