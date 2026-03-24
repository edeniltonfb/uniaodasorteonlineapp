import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unio_da_sorte/models/user.dart';
import 'package:unio_da_sorte/models/rifa.dart';
import 'package:unio_da_sorte/services/api_client.dart';
import 'package:unio_da_sorte/services/auth_service.dart';
import 'package:unio_da_sorte/services/rifa_service.dart';
import 'package:unio_da_sorte/services/print_test_service.dart';
import 'package:unio_da_sorte/models/print_command.dart';
import 'package:unio_da_sorte/services/vendas_service.dart';
import 'package:unio_da_sorte/models/relacao_vendas.dart';
import 'package:unio_da_sorte/models/consultar_numero_result.dart';
import 'package:unio_da_sorte/services/bluetooth_printer_service.dart';
import 'package:unio_da_sorte/services/servas_service.dart';
import 'package:unio_da_sorte/models/serva.dart';
import 'package:unio_da_sorte/models/serva_disponibilidade.dart';
import 'package:unio_da_sorte/models/consultar_bilhete_result.dart';

class AuthSession extends ChangeNotifier {
  static const _storageKeyUser = 'auth.user';
  static const _storageKeySelectedRifa = 'auth.selectedRifa';

  final String baseUrl;
  final int empresaId;

  late final ApiClient _apiClient;
  late final AuthService _authService;
  late final RifaService _rifaService;
  late final PrintTestService _printTestService;
  late final VendasService _vendasService;
  late final ServasService _servasService;
  late final BluetoothPrinterService _printerService;

  bool _loggingOut = false;

  bool _initializing = true;
  bool get isInitializing => _initializing;

  User? _user;
  User? get user => _user;
  bool get isLoggedIn => _user != null && _user!.token.isNotEmpty;
  bool get isWhatsappValidado => _user?.validado ?? true;

  Rifa? _selectedRifa;
  Rifa? get selectedRifa => _selectedRifa;

  AuthSession({
    required this.baseUrl,
    required this.empresaId,
  }) {
    _apiClient = ApiClient(
      baseUrl: baseUrl,
      empresaId: empresaId,
      onUnauthorized: (statusCode) => logout(reason: 'HTTP $statusCode'),
    );
    _authService = AuthService(_apiClient);
    _rifaService = RifaService(_apiClient);
    _printTestService = PrintTestService(_apiClient);
    _vendasService = VendasService(_apiClient);
    _servasService = ServasService(_apiClient);
    _printerService = BluetoothPrinterService();
  }

  BluetoothPrinterService get printer => _printerService;

  Future<void> printCommands({required List<PrintCommand> commands}) => _printerService.printCommands(commands: commands);

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _user = User.fromStorageString(prefs.getString(_storageKeyUser));
      _apiClient.setBearerToken(_user?.token);
      _selectedRifa = Rifa.fromStorageString(prefs.getString(_storageKeySelectedRifa));

      if (isLoggedIn) {
        try {
          final ok = await _authService.validateToken();
          if (!ok) {
            debugPrint('AuthSession token invalid (validateToken returned false). Logging out.');
            await logout(reason: 'invalid token');
          }
        } catch (e) {
          // Qualquer falha na validação (incl. 401/403) deve resultar em logout.
          debugPrint('AuthSession validateToken failed: $e');
          await logout(reason: 'validateToken failed');
        }
      }
    } catch (e) {
      debugPrint('AuthSession init failed: $e');
      _user = null;
      _apiClient.setBearerToken(null);
      _selectedRifa = null;
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<void> login({required String login, required String password}) async {
    final logged = await _authService.login(login: login, password: password);
    _user = logged;
    _apiClient.setBearerToken(logged.token);
    _selectedRifa = null; // a cada login, limpar a seleção
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKeyUser, logged.toStorageString());
      await prefs.remove(_storageKeySelectedRifa);
    } catch (e) {
      debugPrint('AuthSession persist failed: $e');
    }
  }

  Future<void> selectRifa(Rifa? rifa) async {
    _selectedRifa = rifa;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (rifa == null) {
        await prefs.remove(_storageKeySelectedRifa);
      } else {
        await prefs.setString(_storageKeySelectedRifa, rifa.toStorageString());
      }
    } catch (e) {
      debugPrint('AuthSession persist selectedRifa failed: $e');
    }
  }

  Future<List<Rifa>> listRifas() => _rifaService.listRifas();

  Future<List<PrintCommand>> fetchPrinterTestCommands() => _printTestService.fetchTestPrint();

  Future<RelacaoVendas> fetchRelacaoVendas({required int rifaId}) => _vendasService.fetchRelacaoVendas(rifaId: rifaId);

  Future<ConsultarNumeroResult> consultarNumero({required int rifaId, required String numero}) => _vendasService.consultarNumero(rifaId: rifaId, numero: numero);

  Future<List<String>> sugerirPalpites({required int rifaId}) => _vendasService.sugerirPalpites(rifaId: rifaId);

  Future<List<PrintCommand>> registrarVenda({
    required int rifaId,
    required List<String> numeros,
    required String nomeApostador,
    required String telefoneApostador,
    String? cidadeApostador,
  }) =>
      _vendasService.registrarVenda(
        rifaId: rifaId,
        numeros: numeros,
        nomeApostador: nomeApostador,
        telefoneApostador: telefoneApostador,
        cidadeApostador: cidadeApostador,
      );

  Future<ConsultarBilheteResult> consultarBilhete({required String id}) => _vendasService.consultarBilhete(id: id);

  Future<void> cancelarVenda({required int rifaId, required int vendaOnlineId}) => _vendasService.cancelarVenda(rifaId: rifaId, vendaOnlineId: vendaOnlineId);

  Future<void> solicitarReimpressao({required int vendaOnlineId}) => _vendasService.solicitarReimpressao(vendaOnlineId: vendaOnlineId);

  Future<List<PrintCommand>> reimprimirBilhete({required int vendaOnlineId}) => _vendasService.reimprimirBilhete(vendaOnlineId: vendaOnlineId);

  Future<List<Serva>> listarServas() => _servasService.listarServas();

  Future<List<ServaDisponibilidadeItem>> verificarServa({required String numero}) =>
      _servasService.verificarDisponibilidade(numero: numero);

  Future<void> cadastrarServa({required String numero, required List<int> modeloIds}) =>
      _servasService.cadastrarServa(numero: numero, modeloIds: modeloIds);

  Future<void> excluirServa({required String numero, required List<int> modeloIds}) =>
      _servasService.excluirServa(numero: numero, modeloIds: modeloIds);

  Future<void> logout({String? reason}) async {
    if (_loggingOut) return;
    _loggingOut = true;
    if (reason != null && reason.trim().isNotEmpty) debugPrint('AuthSession logout triggered: $reason');
    _user = null;
    _apiClient.setBearerToken(null);
    _selectedRifa = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKeyUser);
      await prefs.remove(_storageKeySelectedRifa);
    } catch (e) {
      debugPrint('AuthSession logout persist failed: $e');
    } finally {
      _loggingOut = false;
    }
  }

  Future<void> changePassword({required String senhaAtual, required String senhaNova}) async {
    await _authService.changePassword(senhaAtual: senhaAtual, senhaNova: senhaNova);
    if (_user != null) {
      final updated = _user!.copyWith(senhaAlterada: true, updatedAt: DateTime.now());
      _user = updated;
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_storageKeyUser, updated.toStorageString());
      } catch (e) {
        debugPrint('AuthSession persist after changePassword failed: $e');
      }
    }
  }

  Future<void> validarWhatsapp({required String codigo}) async {
    await _authService.validarWhatsappCodigo(codigo: codigo);

    if (_user != null && !_user!.validado) {
      final updated = _user!.copyWith(validado: true, updatedAt: DateTime.now());
      _user = updated;
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_storageKeyUser, updated.toStorageString());
      } catch (e) {
        debugPrint('AuthSession persist after validarWhatsapp failed: $e');
      }
    }
  }

  Future<void> solicitarCodigoWhatsapp({required String whatsappDigits}) =>
      _authService.informarWhatsapp(whatsappDigits: whatsappDigits);

  @override
  void dispose() {
    unawaited(_printerService.disconnect());
    _apiClient.dispose();
    super.dispose();
  }
}
