import 'package:flutter/foundation.dart';
import 'package:unio_da_sorte/models/relacao_vendas.dart';
import 'package:unio_da_sorte/models/consultar_numero_result.dart';
import 'package:unio_da_sorte/models/print_command.dart';
import 'package:unio_da_sorte/models/consultar_bilhete_result.dart';
import 'package:unio_da_sorte/services/api_client.dart';

class VendasService {
  final ApiClient _api;
  VendasService(this._api);

  Future<List<String>> sugerirPalpites({required int rifaId}) async {
    final apiRes = await _api.getAny('/palpite', queryParameters: {'rifaid': rifaId.toString()});
    final raw = apiRes.data;
    if (raw is! List) {
      debugPrint('VendasService sugerirPalpites: unexpected data type: ${raw.runtimeType}');
      return const <String>[];
    }
    return raw.whereType<String>().toList(growable: false);
  }

  Future<RelacaoVendas> fetchRelacaoVendas({required int rifaId}) async {
    final apiRes = await _api.getJson('/relacaovendas', queryParameters: {'rifaId': rifaId.toString()});
    final data = apiRes.data;

    if (data is! Map<String, dynamic>) {
      debugPrint('VendasService fetchRelacaoVendas: unexpected data type: ${data.runtimeType}');
      return RelacaoVendas(
        dataRifa: '',
        titulo: '',
        imageUrl: null,
        arrecadacao: 0,
        comissao: 0,
        vendas: const [],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }

    return RelacaoVendas.fromJson(data);
  }

  Future<ConsultarNumeroResult> consultarNumero({required int rifaId, required String numero}) async {
    final apiRes = await _api.getJson(
      '/consultarnumero',
      queryParameters: {
        'rifaId': rifaId.toString(),
        'numero': numero,
      },
    );

    final data = apiRes.data;
    if (data == null || data.isEmpty) {
      debugPrint('VendasService consultarNumero: empty data');
      return ConsultarNumeroResult(
        disponivel: false,
        semelhantes: const [],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }

    return ConsultarNumeroResult.fromJson(data);
  }

  Future<List<PrintCommand>> registrarVenda({
    required int rifaId,
    required List<String> numeros,
    required String nomeApostador,
    required String telefoneApostador,
    String? cidadeApostador,
  }) async {
    final apiRes = await _api.postAny(
      '/registrarvenda',
      body: {
        'rifaId': rifaId,
        'numeros': numeros,
        'nomeApostador': nomeApostador,
        'telefoneApostador': telefoneApostador,
        if (cidadeApostador != null && cidadeApostador.trim().isNotEmpty) 'cidadeApostador': cidadeApostador.trim(),
      },
    );

    final raw = apiRes.data;
    if (raw is! List) {
      debugPrint('VendasService registrarVenda: unexpected data type: ${raw.runtimeType}');
      return const <PrintCommand>[];
    }

    final commands = <PrintCommand>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        commands.add(PrintCommand.fromJson(item));
      } else {
        debugPrint('VendasService registrarVenda: skipping invalid command item: ${item.runtimeType}');
      }
    }
    return commands;
  }

  Future<void> cancelarVenda({required int rifaId, required int vendaOnlineId}) async {
    await _api.postAny(
      '/cancelarvenda',
      body: {
        'vendaOnlineId': vendaOnlineId,
        'rifaId': rifaId,
      },
    );
  }

  Future<void> solicitarReimpressao({required int vendaOnlineId}) async {
    await _api.putAny(
      '/solicitarreimpressao',
      queryParameters: {'vendaOnlineId': vendaOnlineId.toString()},
    );
  }

  Future<List<PrintCommand>> reimprimirBilhete({required int vendaOnlineId}) async {
    final apiRes = await _api.putAny(
      '/reimprimirbilhete',
      queryParameters: {'vendaOnlineId': vendaOnlineId.toString()},
    );

    final raw = apiRes.data;
    if (raw is! List) {
      debugPrint('VendasService reimprimirBilhete: unexpected data type: ${raw.runtimeType}');
      return const <PrintCommand>[];
    }

    final commands = <PrintCommand>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        commands.add(PrintCommand.fromJson(item));
      } else {
        debugPrint('VendasService reimprimirBilhete: skipping invalid command item: ${item.runtimeType}');
      }
    }

    return commands;
  }

  Future<ConsultarBilheteResult> consultarBilhete({required String id}) async {
    final apiRes = await _api.getJson('/consultarbilhete', queryParameters: {'id': id});
    final raw = apiRes.data ?? <String, dynamic>{};
    if (raw.isEmpty) {
      debugPrint('VendasService consultarBilhete: empty data');
      return ConsultarBilheteResult(nome: '', whatsapp: '', cidade: '', jogos: const <String>[], createdAt: DateTime.now(), updatedAt: DateTime.now());
    }
    return ConsultarBilheteResult.fromJson(raw);
  }
}
