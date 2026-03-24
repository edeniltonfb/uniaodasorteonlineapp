import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class IbgeCidadesService {
  static const _endpoint = 'https://servicodados.ibge.gov.br/api/v1/localidades/municipios?orderBy=nome';

  List<String>? _cache;
  Future<List<String>>? _inFlight;

  Future<List<String>> fetchAll() {
    final cached = _cache;
    if (cached != null) return Future.value(cached);
    final inflight = _inFlight;
    if (inflight != null) return inflight;

    final fut = _fetchAllInternal();
    _inFlight = fut;
    return fut;
  }

  Future<List<String>> _fetchAllInternal() async {
    try {
      final uri = Uri.parse(_endpoint);
      final res = await http.get(uri, headers: const {'accept': 'application/json'});
      debugPrint('IbgeCidadesService GET $uri -> HTTP ${res.statusCode}');
      if (res.statusCode < 200 || res.statusCode >= 300) {
        return const <String>[];
      }

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! List) return const <String>[];

      final cities = <String>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final nome = item['nome'];
          if (nome is String && nome.trim().isNotEmpty) cities.add(nome.trim());
        }
      }

      _cache = cities;
      return cities;
    } catch (e) {
      debugPrint('IbgeCidadesService fetchAll failed: $e');
      return const <String>[];
    } finally {
      _inFlight = null;
    }
  }
}
