import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/models/consultar_bilhete_result.dart';
import 'package:unio_da_sorte/nav.dart';
import 'package:unio_da_sorte/pages/sale_entry_page.dart';
import 'package:unio_da_sorte/services/ibge_cidades_service.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class SaleEntryDezenasPage extends StatefulWidget {
  const SaleEntryDezenasPage({super.key});

  @override
  State<SaleEntryDezenasPage> createState() => _SaleEntryDezenasPageState();
}

class _SaleEntryDezenasPageState extends State<SaleEntryDezenasPage> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cidadeController = TextEditingController();

  bool _cidadeFocusListenerAttached = false;

  final _dezenasControllers = List.generate(10, (_) => TextEditingController());
  final _dezenasFocus = List.generate(10, (_) => FocusNode());

  final _cidadesService = IbgeCidadesService();
  List<String> _allCidades = const <String>[];
  bool _loadingCidades = false;

  final List<String> _jogos = <String>[];

  bool _submitting = false;
  String? _submitError;

  bool _generatingGame = false;
  int? _generatingIndex;
  int _generateRunId = 0;

  bool _autoConnectingPrinter = false;
  String? _autoConnectPrinterError;

  @override
  void initState() {
    super.initState();
    Future.microtask(_tryAutoConnectPrinter);
    Future.microtask(_loadCidades);
  }

  Future<void> _tryAutoConnectPrinter() async {
    if (!mounted) return;
    final session = context.read<AuthSession>();
    if (session.printer.isConnected) return;

    setState(() {
      _autoConnectingPrinter = true;
      _autoConnectPrinterError = null;
    });

    try {
      final connected = await session.printer.tryAutoConnectLastPrinter();
      debugPrint(
          'SaleEntryDezenasPage auto-connect printer result: $connected');
    } catch (e) {
      debugPrint('SaleEntryDezenasPage auto-connect printer failed: $e');
      if (!mounted) return;
      setState(() => _autoConnectPrinterError =
          'Não foi possível reconectar à impressora automaticamente.');
    } finally {
      if (!mounted) return;
      setState(() => _autoConnectingPrinter = false);
    }
  }

  Future<void> _loadCidades() async {
    if (_loadingCidades) return;
    setState(() => _loadingCidades = true);
    try {
      final list = await _cidadesService.fetchAll();
      if (!mounted) return;
      setState(() => _allCidades = list);
    } finally {
      if (!mounted) return;
      setState(() => _loadingCidades = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _cidadeController.dispose();
    for (final c in _dezenasControllers) {
      c.dispose();
    }
    for (final f in _dezenasFocus) {
      f.dispose();
    }
    super.dispose();
  }

  void _onDezenaChanged(int index, String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final normalized = digits.length <= 2 ? digits : digits.substring(0, 2);
    if (normalized != raw) {
      _dezenasControllers[index].value = TextEditingValue(
          text: normalized,
          selection: TextSelection.collapsed(offset: normalized.length));
    }

    if (normalized.length == 2) {
      if (index < _dezenasFocus.length - 1) {
        _dezenasFocus[index + 1].requestFocus();
      } else {
        FocusManager.instance.primaryFocus?.unfocus();
      }
    }

    setState(() {});
  }

  bool _validateAndBuildGame(
      {required void Function(String message) onError,
      required void Function(String game) onOk}) {
    final dezenas =
        _dezenasControllers.map((c) => c.text.trim()).toList(growable: false);

    if (dezenas.any((d) => d.length != 2)) {
      onError('Preencha as 10 dezenas com 2 dígitos.');
      return false;
    }

    final counts = <String, int>{};
    for (final d in dezenas) {
      counts[d] = (counts[d] ?? 0) + 1;
    }

    final hasTooManyRepeats = counts.values.any((c) => c > 3);
    if (hasTooManyRepeats) {
      onError(
          'Regra inválida: não pode ter mais de 3 dezenas repetidas no mesmo jogo.');
      return false;
    }

    final game = dezenas.join('.');
    onOk(game);
    return true;
  }

  void _clearDezenasAndFocus() {
    for (final c in _dezenasControllers) {
      c.clear();
    }
    _dezenasFocus.first.requestFocus();
    setState(() {});
  }

  List<String> _generateRandomDezenas() {
    final rnd = Random();
    final counts = <String, int>{};
    final dezenas = <String>[];

    while (dezenas.length < 10) {
      final n = rnd.nextInt(100);
      final d = n.toString().padLeft(2, '0');
      final next = (counts[d] ?? 0) + 1;
      if (next > 3) continue;
      counts[d] = next;
      dezenas.add(d);
    }
    return dezenas;
  }

  Future<void> _generateAndAnimateFill() async {
    if (_generatingGame) return;
    final runId = ++_generateRunId;

    setState(() {
      _generatingGame = true;
      _generatingIndex = null;
    });

    try {
      final dezenas = _generateRandomDezenas();

      for (var i = 0; i < dezenas.length; i++) {
        if (!mounted) return;
        if (runId != _generateRunId) return;

        setState(() => _generatingIndex = i);

        final value = dezenas[i];
        _dezenasControllers[i].value = TextEditingValue(
            text: value,
            selection: TextSelection.collapsed(offset: value.length));
        _onDezenaChanged(i, value);

        await Future.delayed(const Duration(milliseconds: 85));
      }

      if (!mounted) return;
      setState(() => _generatingIndex = null);
    } catch (e) {
      debugPrint('SaleEntryDezenasPage generate game failed: $e');
    } finally {
      if (!mounted) return;
      setState(() => _generatingGame = false);
    }
  }

  void _addGame() {
    final messenger = ScaffoldMessenger.of(context);
    _validateAndBuildGame(
      onError: (m) => messenger.showSnackBar(SnackBar(content: Text(m))),
      onOk: (g) {
        setState(() => _jogos.add(g));
        _clearDezenasAndFocus();
      },
    );
  }

  Future<void> _openRepeatGameSheet() async {
    final cs = Theme.of(context).colorScheme;
    final controller = TextEditingController();
    String? error;
    bool loading = false;

    ConsultarBilheteResult? res;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md,
                  AppSpacing.xl, AppSpacing.xl + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Repetir jogo',
                      style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Digite o identificador do bilhete para carregar nome, WhatsApp, cidade e jogos.',
                    style: Theme.of(ctx)
                        .textTheme
                        .bodyMedium!
                        .withColor(cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Identificador do bilhete',
                      prefixIcon: Icon(Icons.confirmation_number_outlined,
                          color: cs.primary),
                      suffixIcon: controller.text.trim().isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar',
                              onPressed: loading
                                  ? null
                                  : () =>
                                      setSheetState(() => controller.clear()),
                              icon:
                                  Icon(Icons.close, color: cs.onSurfaceVariant),
                            ),
                    ),
                    onChanged: (_) => setSheetState(() {}),
                    onSubmitted: (_) async {
                      if (loading) return;
                      final id = controller.text.trim();
                      if (id.isEmpty) return;
                      setSheetState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final session = sheetContext.read<AuthSession>();
                        res = await session.consultarBilhete(id: id);
                        if (!sheetContext.mounted) return;
                        sheetContext.pop();
                      } catch (e) {
                        debugPrint(
                            'RepeatGameSheet consultarBilhete failed: $e');
                        setSheetState(() => error = e.toString());
                      } finally {
                        setSheetState(() => loading = false);
                      }
                    },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(error!,
                        style: Theme.of(ctx)
                            .textTheme
                            .bodyMedium!
                            .withColor(cs.error)),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: loading
                          ? null
                          : () async {
                              final id = controller.text.trim();
                              if (id.isEmpty) return;
                              setSheetState(() {
                                loading = true;
                                error = null;
                              });
                              try {
                                final session =
                                    sheetContext.read<AuthSession>();
                                res = await session.consultarBilhete(id: id);
                                if (!sheetContext.mounted) return;
                                sheetContext.pop();
                              } catch (e) {
                                debugPrint(
                                    'RepeatGameSheet consultarBilhete failed: $e');
                                setSheetState(() => error = e.toString());
                              } finally {
                                setSheetState(() => loading = false);
                              }
                            },
                      style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg))),
                      child: loading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator.adaptive(
                                  strokeWidth: 2,
                                  valueColor:
                                      AlwaysStoppedAnimation(cs.onPrimary)),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search, color: cs.onPrimary),
                                const SizedBox(width: AppSpacing.sm),
                                Text('Consultar bilhete',
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .labelLarge!
                                        .withColor(cs.onPrimary)),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      onPressed: loading ? null : () => sheetContext.pop(),
                      style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg))),
                      child: Text('Cancelar',
                          style: Theme.of(ctx)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.primary)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    controller.dispose();

    if (res == null || !mounted) return;
    final loaded = res!;

    setState(() {
      _nameController.text = loaded.nome;
      _phoneController.text = loaded.whatsapp;
      _cidadeController.text = loaded.cidade;
      _jogos
        ..clear()
        ..addAll(loaded.jogos);
    });
  }

  bool get _canSubmit {
    if (_submitting) return false;
    if (_jogos.isEmpty) return false;
    if (_nameController.text.trim().length < 2) return false;
    if (_phoneController.text.trim().length < 8) return false;
    if (_cidadeController.text.trim().length < 3) return false;
    return true;
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final session = context.read<AuthSession>();
    final rifaId = session.selectedRifa?.id;

    if (rifaId == null) {
      setState(() => _submitError = 'Selecione uma rifa antes de concluir.');
      return;
    }

    if (!session.printer.isConnected) {
      setState(() => _submitError =
          'Conecte-se a uma impressora Bluetooth antes de registrar a venda.');
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final commands = await session.registrarVenda(
        rifaId: rifaId,
        numeros: List.of(_jogos),
        nomeApostador: _nameController.text.trim(),
        telefoneApostador: _phoneController.text.trim(),
        cidadeApostador: _cidadeController.text.trim(),
      );

      if (commands.isNotEmpty) {
        await session.printCommands(commands: commands);
      }

      if (!mounted) return;
      setState(() {
        _jogos.clear();
        _submitError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venda registrada com sucesso.')));
    } catch (e) {
      debugPrint('SaleEntryDezenasPage submit failed: $e');
      if (!mounted) return;
      setState(() => _submitError = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _submitting = false);
    }
  }

  String _formatCurrencyBr(double value) {
    final s = value.toStringAsFixed(2).replaceAll('.', ',');
    return 'R\$ $s';
  }

  Future<void> _openSubmitSheet() async {
    if (!_canSubmit) return;
    final cs = Theme.of(context).colorScheme;

    final total = _jogos.length * 10.0;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.xl + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Confirmar Venda',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text('Revise o jogo e o valor antes de enviar.',
                  style: Theme.of(ctx)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onSurfaceVariant)),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(AppRadius.lg)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.person_outline, color: cs.primary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                            child: Text(_nameController.text.trim(),
                                style: Theme.of(ctx).textTheme.titleMedium)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Icon(Icons.phone_outlined, color: cs.primary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                            child: Text(_phoneController.text.trim(),
                                style: Theme.of(ctx).textTheme.bodyMedium)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Icon(Icons.location_city_outlined, color: cs.primary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                            child: Text(_cidadeController.text.trim(),
                                style: Theme.of(ctx).textTheme.bodyMedium)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                      child: Text('Jogos',
                          style: Theme.of(ctx).textTheme.titleMedium)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(999)),
                    child: Text('${_jogos.length} × ${_formatCurrencyBr(10.0)}',
                        style: Theme.of(ctx)
                            .textTheme
                            .labelLarge!
                            .withColor(cs.onPrimaryContainer)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _jogos.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (_, i) {
                    final jogo = _jogos[i];
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                      decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(AppRadius.lg)),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                                color: cs.tertiaryContainer,
                                borderRadius: BorderRadius.circular(999)),
                            child: Text('${i + 1}',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .labelMedium!
                                    .withColor(cs.onTertiaryContainer)),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                              child: Text(jogo,
                                  style: Theme.of(ctx).textTheme.bodyMedium,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              /* Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.lg)),
                child: Row(
                  children: [
                    Icon(Icons.payments_outlined, color: cs.onPrimaryContainer),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                        child: Text('Total',
                            style: Theme.of(ctx)
                                .textTheme
                                .titleMedium!
                                .withColor(cs.onPrimaryContainer))),
                    Text(_formatCurrencyBr(total),
                        style: Theme.of(ctx)
                            .textTheme
                            .titleLarge!
                            .withColor(cs.onPrimaryContainer)),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),*/
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: () => ctx.pop(true),
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check, color: cs.onPrimary),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Confirmar e Imprimir (${_formatCurrencyBr(total)})',
                          style: Theme.of(ctx)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.onPrimary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: () => ctx.pop(false),
                  style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Text('Voltar',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelLarge!
                          .withColor(cs.primary)),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      await _submit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSession>();
    final cs = Theme.of(context).colorScheme;
    final selectedRifa = session.selectedRifa;
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Vendas',
          style: TextStyle(color: cs.surface),
        ),
        backgroundColor: cs.primary,
        leading: IconButton(
          onPressed: () => context.pop(),
          tooltip: 'Voltar',
          icon: Icon(Icons.arrow_back, color: cs.surface),
        ),
        actions: [
          IconButton(
            tooltip: 'Selecionar rifa',
            onPressed: () => context.push(AppRoutes.selectRifa),
            icon: Icon(Icons.confirmation_number_outlined, color: cs.surface),
          ),
        ],
      ),
      bottomNavigationBar: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
            bottom: keyboardBottom > 8 ? keyboardBottom - 8 : 0),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl, AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_submitError != null) ...[
                  Text(_submitError!,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .withColor(cs.error)),
                  const SizedBox(height: AppSpacing.sm),
                ],
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _canSubmit ? _openSubmitSheet : null,
                    style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg))),
                    child: _submitting
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator.adaptive(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation(cs.onPrimary)),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check, color: cs.onPrimary),
                              const SizedBox(width: AppSpacing.sm),
                              Text('Concluir Venda',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge!
                                      .withColor(cs.onPrimary)),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.paddingSm,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: selectedRifa == null
                ? NoRifaSelectedCard(
                    onSelect: () => context.push(AppRoutes.selectRifa))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PrinterConnectionStatusCard(
                        connected: session.printer.isConnected,
                        isAutoConnecting: _autoConnectingPrinter,
                        autoConnectError: _autoConnectPrinterError,
                        onOpenPrinter: () =>
                            context.push(AppRoutes.printerTest),
                        onRetry: _tryAutoConnectPrinter,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        child: Padding(
                          padding: AppSpacing.paddingMd,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                        color: cs.tertiaryContainer,
                                        borderRadius: BorderRadius.circular(
                                            AppRadius.lg)),
                                    child: Icon(Icons.person_outline,
                                        color: cs.onTertiaryContainer),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                      child: Text('Dados do apostador',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge)),
                                  FilledButton.tonalIcon(
                                    onPressed: _openRepeatGameSheet,
                                    icon: Icon(Icons.history,
                                        color: cs.onSecondaryContainer),
                                    label: Text('Repetir jogo',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge!
                                            .withColor(
                                                cs.onSecondaryContainer)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              TextField(
                                controller: _nameController,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Nome',
                                  prefixIcon: Icon(Icons.badge_outlined,
                                      color: cs.primary),
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TextField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(15)
                                ],
                                decoration: InputDecoration(
                                  labelText: 'WhatsApp',
                                  hintText: 'DDD + número',
                                  prefixIcon: Icon(Icons.phone_outlined,
                                      color: cs.primary),
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Autocomplete<String>(
                                optionsBuilder: (value) {
                                  final q = value.text.trim();
                                  if (q.length < 3)
                                    return const Iterable<String>.empty();
                                  final ql = q.toLowerCase();
                                  final list = _allCidades.where(
                                      (c) => c.toLowerCase().contains(ql));
                                  return list.take(30);
                                },
                                displayStringForOption: (o) => o,
                                onSelected: (city) {
                                  _cidadeController.text = city;
                                  FocusScope.of(context).unfocus();
                                  setState(() {});
                                },
                                fieldViewBuilder: (ctx, textController,
                                    focusNode, onFieldSubmitted) {
                                  if (textController.text !=
                                      _cidadeController.text) {
                                    textController.text =
                                        _cidadeController.text;
                                    textController.selection =
                                        TextSelection.collapsed(
                                            offset: textController.text.length);
                                  }

                                  if (!_cidadeFocusListenerAttached) {
                                    _cidadeFocusListenerAttached = true;
                                    focusNode.addListener(() {
                                      if (!focusNode.hasFocus) {
                                        _cidadeController.text =
                                            textController.text;
                                        if (mounted) setState(() {});
                                      }
                                    });
                                  }

                                  return TextField(
                                    controller: textController,
                                    focusNode: focusNode,
                                    textInputAction: TextInputAction.done,
                                    decoration: InputDecoration(
                                      labelText: 'Cidade (IBGE)',
                                      hintText: 'Digite ao menos 3 caracteres',
                                      prefixIcon: Icon(
                                          Icons.location_city_outlined,
                                          color: cs.primary),
                                      suffixIcon: _loadingCidades
                                          ? const Padding(
                                              padding: EdgeInsets.all(14),
                                              child: SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator
                                                          .adaptive(
                                                              strokeWidth: 2)),
                                            )
                                          : null,
                                    ),
                                    onChanged: (v) {
                                      _cidadeController.text = v;
                                      setState(() {});
                                    },
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Card(
                        child: Padding(
                          padding: AppSpacing.paddingXl,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                        color: cs.primaryContainer,
                                        borderRadius: BorderRadius.circular(
                                            AppRadius.lg)),
                                    child: Icon(Icons.grid_view_outlined,
                                        color: cs.onPrimaryContainer),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                      child: Text('Montar jogo',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge)),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: 10,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 5,
                                  mainAxisSpacing: AppSpacing.sm,
                                  crossAxisSpacing: AppSpacing.sm,
                                  childAspectRatio: 1.25,
                                ),
                                itemBuilder: (ctx, i) {
                                  final isAnimating = _generatingIndex == i;
                                  return AnimatedScale(
                                    duration: const Duration(milliseconds: 140),
                                    curve: Curves.easeOut,
                                    scale: isAnimating ? 1.06 : 1.0,
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      curve: Curves.easeOut,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(AppRadius.lg),
                                        boxShadow: isAnimating
                                            ? [
                                                BoxShadow(
                                                    color: cs.primary
                                                        .withValues(
                                                            alpha: 0.18),
                                                    blurRadius: 18,
                                                    spreadRadius: 0,
                                                    offset: const Offset(0, 6)),
                                              ]
                                            : const [],
                                      ),
                                      child: TextField(
                                        controller: _dezenasControllers[i],
                                        focusNode: _dezenasFocus[i],
                                        keyboardType: TextInputType.number,
                                        textInputAction: i == 9
                                            ? TextInputAction.done
                                            : TextInputAction.next,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                        textAlign: TextAlign.center,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                          LengthLimitingTextInputFormatter(2)
                                        ],
                                        decoration: InputDecoration(
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 10, vertical: 12),
                                        ),
                                        onChanged: (v) =>
                                            _onDezenaChanged(i, v),
                                        onSubmitted: (_) {
                                          if (i < 9) {
                                            _dezenasFocus[i + 1].requestFocus();
                                          }
                                        },
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 52,
                                      child: OutlinedButton.icon(
                                        onPressed: _generatingGame
                                            ? null
                                            : () {
                                                _clearDezenasAndFocus();
                                                _generateAndAnimateFill();
                                              },
                                        icon: _generatingGame
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator
                                                    .adaptive(
                                                        strokeWidth: 2,
                                                        valueColor:
                                                            AlwaysStoppedAnimation(
                                                                cs.primary)),
                                              )
                                            : Icon(Icons.auto_awesome,
                                                color: cs.primary),
                                        label: Text('Gerar jogo',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge!
                                                .withColor(cs.primary)),
                                        style: OutlinedButton.styleFrom(
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        AppRadius.lg))),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: SizedBox(
                                      height: 52,
                                      child: FilledButton.tonal(
                                        onPressed: _addGame,
                                        style: FilledButton.styleFrom(
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        AppRadius.lg))),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.add, color: cs.primary),
                                            const SizedBox(
                                                width: AppSpacing.sm),
                                            Text('Adicionar',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelLarge!
                                                    .withColor(cs.onSurface)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              SizedBox(
                                height: 52,
                                child: OutlinedButton.icon(
                                  onPressed: _jogos.isEmpty
                                      ? null
                                      : () => setState(() => _jogos.clear()),
                                  icon: Icon(Icons.delete_outline,
                                      color: cs.primary),
                                  label: Text('Limpar jogos adicionados',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge!
                                          .withColor(cs.primary)),
                                  style: OutlinedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppRadius.lg))),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                              child: Text('Jogos adicionados',
                                  style:
                                      Theme.of(context).textTheme.titleLarge)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.sm),
                            decoration: BoxDecoration(
                                color: cs.surfaceContainerHighest
                                    .withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(999)),
                            child: Text('${_jogos.length}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge!
                                    .withColor(cs.onSurfaceVariant)),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_jogos.isEmpty)
                        Card(
                          child: Padding(
                            padding: AppSpacing.paddingXl,
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                      color: cs.surfaceContainerHighest
                                          .withValues(alpha: 0.65),
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.lg)),
                                  child: Icon(Icons.info_outline,
                                      color: cs.primary),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Text(
                                    'Nenhum jogo adicionado ainda. Preencha as 10 dezenas e toque em “Adicionar jogo”.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium!
                                        .withColor(cs.onSurfaceVariant),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _jogos.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (ctx, idx) {
                            final jogo = _jogos[idx];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.lg,
                                    vertical: AppSpacing.sm),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        jogo,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    IconButton(
                                      tooltip: 'Remover',
                                      onPressed: () =>
                                          setState(() => _jogos.removeAt(idx)),
                                      icon: Icon(Icons.close,
                                          color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class NoRifaSelectedCard extends StatelessWidget {
  final VoidCallback onSelect;
  const NoRifaSelectedCard({super.key, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Card(
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.xl)),
                  child: Icon(Icons.confirmation_number_outlined,
                      color: cs.onPrimaryContainer),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Selecione uma rifa',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Para registrar vendas, primeiro escolha a rifa em que você vai operar.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  height: 52,
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onSelect,
                    style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg))),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search, color: cs.onPrimary),
                        const SizedBox(width: AppSpacing.sm),
                        Text('Selecionar rifa',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge!
                                .withColor(cs.onPrimary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
