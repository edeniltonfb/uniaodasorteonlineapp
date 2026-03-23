import 'package:flutter/foundation.dart';
import 'package:unio_da_sorte/models/serva.dart';
import 'package:unio_da_sorte/models/serva_disponibilidade.dart';
import 'package:unio_da_sorte/services/api_client.dart';

class ServasService {
  final ApiClient _api;
  ServasService(this._api);

  Future<List<Serva>> listarServas() async {
    final apiRes = await _api.getAny('/listarservas');
    return Serva.listFromApiData(apiRes.data);
  }

  Future<List<ServaDisponibilidadeItem>> verificarDisponibilidade({required String numero}) async {
    final apiRes = await _api.getAny('/verificarserva', queryParameters: {'numero': numero});
    final raw = apiRes.data;

    if (raw is! List) {
      debugPrint('ServasService verificarDisponibilidade: unexpected data type: ${raw.runtimeType}');
      return const <ServaDisponibilidadeItem>[];
    }

    final out = <ServaDisponibilidadeItem>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        out.add(ServaDisponibilidadeItem.fromJson(item));
      } else {
        debugPrint('ServasService verificarDisponibilidade: skipping invalid item: ${item.runtimeType}');
      }
    }
    return out;
  }

  Future<void> cadastrarServa({required String numero, required List<int> modeloIds}) async {
    await _api.postAny(
      '/cadastrarserva',
      body: {
        'numero': numero,
        'modeloList': modeloIds,
      },
    );
  }

  Future<void> excluirServa({required String numero, required List<int> modeloIds}) async {
    // Endpoint fornecido tem provável typo: '/exluirserva'.
    // Mantemos compatibilidade tentando o fornecido e, se falhar, o correto.
    try {
      await _api.deleteAny(
        '/exluirserva',
        body: {
          'numero': numero,
          'modeloList': modeloIds,
        },
      );
    } catch (e) {
      debugPrint('ServasService excluirServa: /exluirserva falhou: $e. Tentando /excluirserva...');
      await _api.deleteAny(
        '/excluirserva',
        body: {
          'numero': numero,
          'modeloList': modeloIds,
        },
      );
    }
  }
}
