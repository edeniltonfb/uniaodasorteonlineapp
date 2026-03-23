import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:unio_da_sorte/models/user.dart';
import 'package:unio_da_sorte/services/api_client.dart';

class AuthService {
  final ApiClient _api;
  AuthService(this._api);

  String _sha256(String input) => sha256.convert(utf8.encode(input)).toString();

  Future<User> login({required String login, required String password}) async {
    final apiRes = await _api.postJson(
      '/login',
      body: {
        'login': login,
        'password': _sha256(password),
      },
    );

    final data = apiRes.data ?? <String, dynamic>{};
    final now = DateTime.now();
    return User(
      userId: (data['userId'] as num).toInt(),
      name: (data['name'] ?? '') as String,
      token: (data['token'] ?? '') as String,
      profile: (data['profile'] ?? '') as String,
      senhaAlterada: (data['senhaAlterada'] ?? false) as bool,
      validado: (data['validado'] ?? true) as bool,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Informa o WhatsApp (sem máscara) para o backend enviar o código.
  /// Endpoint: POST /informarwhatsapp
  /// Body: { "whatsapp": "<digits>" }
  Future<void> informarWhatsapp({required String whatsappDigits}) async {
    await _api.postAny('/informarwhatsapp', body: {'whatsapp': whatsappDigits});
  }

  /// Valida o código de 6 dígitos recebido no WhatsApp.
  /// Endpoint: POST /validarwhatsapp
  /// Body: { "codigo": "<6 digits>" }
  Future<void> validarWhatsappCodigo({required String codigo}) async {
    await _api.postAny('/validarwhatsapp', body: {'codigo': codigo.trim()});
  }

  Future<void> changePassword({required String senhaAtual, required String senhaNova}) async {
    await _api.putJson(
      '/alterarsenha',
      queryParameters: {
        'senhaAtual': _sha256(senhaAtual),
        'senhaNova': _sha256(senhaNova),
      },
    );
  }

  /// Valida se o token atual (Bearer) ainda está válido.
  /// Retorna `true` se o backend responder success=true.
  Future<bool> validateToken() async {
    final res = await _api.postEmpty('/validartoken');
    return res.success;
  }
}
