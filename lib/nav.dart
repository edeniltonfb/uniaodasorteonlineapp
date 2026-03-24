import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:unio_da_sorte/pages/home_page.dart';
import 'package:unio_da_sorte/pages/change_password_page.dart';
import 'package:unio_da_sorte/pages/login_page.dart';
import 'package:unio_da_sorte/pages/rifa_selection_page.dart';
import 'package:unio_da_sorte/pages/printer_test_page.dart';
import 'package:unio_da_sorte/pages/sale_entry_dezena_page.dart';
import 'package:unio_da_sorte/pages/splash_page.dart';
import 'package:unio_da_sorte/pages/sales_list_page.dart';
import 'package:unio_da_sorte/pages/sale_entry_page.dart';
import 'package:unio_da_sorte/pages/servas_page.dart';
import 'package:unio_da_sorte/pages/whatsapp_validation_page.dart';
import 'package:unio_da_sorte/state/auth_session.dart';

class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String home = '/';
  static const String changePassword = '/alterar-senha';
  static const String selectRifa = '/selecionar-rifa';
  static const String printerTest = '/testar-impressora';
  static const String salesList = '/relacao-vendas';
  static const String salesEntry = '/vendas';
  static const String servas = '/servas';
  static const String whatsappValidation = '/validar-whatsapp';
}

class GoRouterRefresh {
  final AuthSession _session;
  late final GoRouter router;

  GoRouterRefresh(this._session) {
    router = GoRouter(
      initialLocation: AppRoutes.splash,
      refreshListenable: _session,
      redirect: (context, state) {
        final loc = state.uri.path;

        if (_session.isInitializing) {
          return loc == AppRoutes.splash ? null : AppRoutes.splash;
        }

        final loggedIn = _session.isLoggedIn;

        if (!loggedIn) {
          return loc == AppRoutes.login ? null : AppRoutes.login;
        }

        // Usuário logado mas com WhatsApp não validado: bloquear funcionalidades sensíveis.
        final needsValidation = !_session.isWhatsappValidado;
        const blocked = {AppRoutes.servas, AppRoutes.salesEntry, AppRoutes.salesList};
        if (needsValidation) {
          if (loc != AppRoutes.whatsappValidation && blocked.contains(loc)) return AppRoutes.whatsappValidation;
          if (loc == AppRoutes.home || loc == AppRoutes.login || loc == AppRoutes.splash) return null;
        }

        if (loc == AppRoutes.login || loc == AppRoutes.splash) {
          return AppRoutes.home;
        }

        if (!needsValidation && loc == AppRoutes.whatsappValidation) return AppRoutes.home;

        return null;
      },
      routes: [
        GoRoute(
          path: AppRoutes.splash,
          name: 'splash',
          pageBuilder: (context, state) => const NoTransitionPage(child: SplashPage()),
        ),
        GoRoute(
          path: AppRoutes.login,
          name: 'login',
          pageBuilder: (context, state) => const NoTransitionPage(child: LoginPage()),
        ),
        GoRoute(
          path: AppRoutes.home,
          name: 'home',
          pageBuilder: (context, state) => const NoTransitionPage(child: HomePage()),
        ),
        GoRoute(
          path: AppRoutes.whatsappValidation,
          name: 'whatsappValidation',
          pageBuilder: (context, state) => const NoTransitionPage(child: WhatsappValidationPage()),
        ),
        GoRoute(
          path: AppRoutes.changePassword,
          name: 'changePassword',
          pageBuilder: (context, state) => const NoTransitionPage(child: ChangePasswordPage()),
        ),
        GoRoute(
          path: AppRoutes.selectRifa,
          name: 'selectRifa',
          pageBuilder: (context, state) => const NoTransitionPage(child: RifaSelectionPage()),
        ),
        GoRoute(
          path: AppRoutes.printerTest,
          name: 'printerTest',
          pageBuilder: (context, state) => const NoTransitionPage(child: PrinterTestPage()),
        ),
        GoRoute(
          path: AppRoutes.salesList,
          name: 'salesList',
          pageBuilder: (context, state) => const NoTransitionPage(child: SalesListPage()),
        ),
        GoRoute(
          path: AppRoutes.salesEntry,
          name: 'salesEntry',
        //  pageBuilder: (context, state) => const NoTransitionPage(child: SaleEntryPage()),
          //pageBuilder: (context, state) => const NoTransitionPage(child: RegistrarApostaPage()),
          pageBuilder: (context, state) => const NoTransitionPage(child: SaleEntryDezenasPage()),
        ),
        GoRoute(
          path: AppRoutes.servas,
          name: 'servas',
          pageBuilder: (context, state) => const NoTransitionPage(child: ServasPage()),
        ),
      ],
    );
  }

  void dispose() {}
}
