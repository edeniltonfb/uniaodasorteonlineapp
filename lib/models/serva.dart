import 'package:flutter/foundation.dart';

@immutable
class ServaModelo {
  final int rifaModeloId;
  final String rifaModeloEmpresa;
  final String rifaModeloDescricao;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ServaModelo({
    required this.rifaModeloId,
    required this.rifaModeloEmpresa,
    required this.rifaModeloDescricao,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ServaModelo.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return ServaModelo(
      rifaModeloId: (json['rifaModeloId'] ?? json['id'] ?? 0) as int,
      rifaModeloEmpresa: (json['rifaModeloEmresa'] ?? json['rifaModeloEmpresa'] ?? json['empresa'] ?? '') as String,
      rifaModeloDescricao: (json['rifaModeloDescricao'] ?? json['descricao'] ?? '') as String,
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toJson() => {
        'rifaModeloId': rifaModeloId,
        'rifaModeloEmpresa': rifaModeloEmpresa,
        'rifaModeloDescricao': rifaModeloDescricao,
      };

  ServaModelo copyWith({
    int? rifaModeloId,
    String? rifaModeloEmpresa,
    String? rifaModeloDescricao,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ServaModelo(
      rifaModeloId: rifaModeloId ?? this.rifaModeloId,
      rifaModeloEmpresa: rifaModeloEmpresa ?? this.rifaModeloEmpresa,
      rifaModeloDescricao: rifaModeloDescricao ?? this.rifaModeloDescricao,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

@immutable
class Serva {
  final String numero;
  final List<ServaModelo> modelos;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Serva({
    required this.numero,
    required this.modelos,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Aceita formatos diferentes de payload, porque o exemplo do backend está
  /// inconsistente (parece um objeto com `numero` + lista solta).
  static List<Serva> listFromApiData(Object? data) {
    final now = DateTime.now();

    if (data is List) {
      final out = <Serva>[];
      for (final item in data) {
        if (item is Map<String, dynamic>) out.add(Serva.fromJson(item));
      }
      return _groupByNumero(out);
    }

    if (data is Map<String, dynamic>) {
      // Caso 1: {"vendas": ...} não; aqui tentamos:
      // - { numero: "1588", modeloList: [ {...}, ... ] }
      // - { numero: "1588", modelos: [ {...}, ... ] }
      // - { numero: "1588", data: [ {...}, ... ] }  (fallback)
      if (data.containsKey('numero')) {
        return _groupByNumero([Serva.fromJson(data)]);
      }

      // Caso 2: { "servas": [ ... ] }
      final servas = data['servas'];
      if (servas is List) {
        return _groupByNumero(servas.whereType<Map<String, dynamic>>().map(Serva.fromJson).toList());
      }

      // Caso 3: Map indexado por numero: { "1588": [ {...}, {...} ] }
      final out = <Serva>[];
      for (final entry in data.entries) {
        final numero = entry.key;
        final rawList = entry.value;
        if (rawList is List) {
          out.add(
            Serva(
              numero: numero,
              modelos: rawList.whereType<Map<String, dynamic>>().map(ServaModelo.fromJson).toList(),
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
      if (out.isNotEmpty) return _groupByNumero(out);
    }

    debugPrint('Serva.listFromApiData: unexpected data: ${data.runtimeType}');
    return const <Serva>[];
  }

  static List<Serva> _groupByNumero(List<Serva> input) {
    if (input.isEmpty) return const <Serva>[];

    final map = <String, Map<int, ServaModelo>>{};
    for (final s in input) {
      final numero = s.numero.trim();
      if (numero.isEmpty) continue;

      final modelosMap = map.putIfAbsent(numero, () => <int, ServaModelo>{});
      for (final m in s.modelos) {
        modelosMap[m.rifaModeloId] = m;
      }
    }

    final now = DateTime.now();
    final out = <Serva>[];
    for (final entry in map.entries) {
      final modelos = entry.value.values.toList()..sort((a, b) => a.rifaModeloId.compareTo(b.rifaModeloId));
      out.add(Serva(numero: entry.key, modelos: modelos, createdAt: now, updatedAt: now));
    }

    out.sort((a, b) {
      final an = int.tryParse(a.numero);
      final bn = int.tryParse(b.numero);
      if (an != null && bn != null) return an.compareTo(bn);
      return a.numero.compareTo(b.numero);
    });
    return out;
  }

  factory Serva.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final numero = (json['numero'] ?? '') as String;

    final rawModelos = json['itemList'] ?? json['modeloList'] ?? json['modelos'] ?? json['lista'] ?? json['data'];
    final modelos = <ServaModelo>[];
    if (rawModelos is List) {
      for (final item in rawModelos) {
        if (item is Map<String, dynamic>) modelos.add(ServaModelo.fromJson(item));
      }
    }

    return Serva(numero: numero, modelos: modelos, createdAt: now, updatedAt: now);
  }

  Map<String, dynamic> toJson() => {
        'numero': numero,
        'modeloList': modelos.map((e) => e.toJson()).toList(),
      };

  Serva copyWith({
    String? numero,
    List<ServaModelo>? modelos,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Serva(
      numero: numero ?? this.numero,
      modelos: modelos ?? this.modelos,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
