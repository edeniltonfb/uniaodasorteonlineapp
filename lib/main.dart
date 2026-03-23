import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/nav.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AuthSession _session;
  late final GoRouterRefresh _router;

  @override
  void initState() {
    super.initState();
    _session = AuthSession(
      baseUrl: 'https://multisorteios.dev/msrifaadmin/api-uniaodasorte',
      empresaId: 1,
    );
    _router = GoRouterRefresh(_session);
    _session.init();
  }

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _session,
      child: MaterialApp.router(
        title: 'União da Sorte Admin',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: ThemeMode.system,
        routerConfig: _router.router,
      ),
    );
  }
}
