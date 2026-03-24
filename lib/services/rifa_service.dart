import 'package:flutter/foundation.dart';
import 'package:unio_da_sorte/models/rifa.dart';
import 'package:unio_da_sorte/services/api_client.dart';

class RifaService {
  final ApiClient _api;
  RifaService(this._api);

  Future<List<Rifa>> listRifas() async {
    final apiRes = await _api.getAny('/listarrifas');
    final raw = apiRes.data;

    if (raw is! List) {
      debugPrint('RifaService listRifas: unexpected data type: ${raw.runtimeType}');
      return [];
    }

    final now = DateTime.now();
    final rifas = <Rifa>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        try {
          rifas.add(
            Rifa(
              id: (item['id'] as num).toInt(),
              dataSorteioFormatada: (item['dataSorteioFormatada'] ?? '') as String,
              tipo: (item['tipo'] ?? '') as String,
              descricao: (item['descricao'] ?? '') as String,
              situacao: (item['situacao'] ?? '') as String,
              createdAt: now,
              updatedAt: now,
              valorAposta: (item['valorAposta'] as num).toDouble(),
            ),
          );
        } catch (e) {
          debugPrint('RifaService listRifas: skip invalid item: $e');
        }
      }
    }
    return rifas;
  }
}
