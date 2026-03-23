import 'package:flutter/foundation.dart';
import 'package:unio_da_sorte/models/print_command.dart';
import 'package:unio_da_sorte/services/api_client.dart';

class PrintTestService {
  final ApiClient _api;
  PrintTestService(this._api);

  Future<List<PrintCommand>> fetchTestPrint() async {
    final apiRes = await _api.getAny('/testarimpressora');
    final raw = apiRes.data;

    if (raw is! List) {
      debugPrint('PrintTestService fetchTestPrint: unexpected data type: ${raw.runtimeType}');
      return [];
    }

    final cmds = <PrintCommand>[];
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        try {
          cmds.add(PrintCommand.fromJson(item));
        } catch (e) {
          debugPrint('PrintTestService fetchTestPrint: skip invalid item: $e');
        }
      }
    }
    return cmds;
  }
}
