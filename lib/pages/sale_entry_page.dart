import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/models/consultar_numero_result.dart';
import 'package:unio_da_sorte/nav.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';
import 'package:unio_da_sorte/utils/br_phone_input_formatter.dart';

class SaleEntryPage extends StatefulWidget {
  const SaleEntryPage({super.key});

  @override
  State<SaleEntryPage> createState() => _SaleEntryPageState();
}

class _SaleEntryPageState extends State<SaleEntryPage> {
  final _numeroController = TextEditingController();
  final _numeroFocus = FocusNode();

  final _selected = <String>[];

  bool _consulting = false;
  String? _consultError;

  bool _guessLoading = false;
  bool _guessCycling = false;
  Timer? _guessTimer;
  int _guessTick = 0;
  List<String> _guesses = const <String>[];

  bool _autoConnectingPrinter = false;
  String? _autoConnectPrinterError;

  @override
  void initState() {
    super.initState();

    Future.microtask(_tryAutoConnectPrinter);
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
      debugPrint('SaleEntryPage auto-connect printer result: $connected');
    } catch (e) {
      debugPrint('SaleEntryPage auto-connect printer failed: $e');
      if (!mounted) return;
      setState(() => _autoConnectPrinterError =
          'Não foi possível reconectar à impressora automaticamente.');
    } finally {
      if (!mounted) return;
      setState(() => _autoConnectingPrinter = false);
    }
  }

  @override
  void dispose() {
    _guessTimer?.cancel();
    _numeroController.dispose();
    _numeroFocus.dispose();
    super.dispose();
  }

  void _stopGuessCycle() {
    _guessTimer?.cancel();
    _guessTimer = null;
    if (!mounted) return;
    setState(() {
      _guessCycling = false;
      _guessLoading = false;
      _guessTick = 0;
    });
  }

  Future<bool> _confirmPalpiteDialog() async {
    final cs = Theme.of(context).colorScheme;
    final res = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (sheetContext) {
        return Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: cs.secondaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.lg)),
                    child: Icon(Icons.auto_awesome,
                        color: cs.onSecondaryContainer),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                      child: Text('Buscar palpite',
                          style: Theme.of(context).textTheme.titleLarge)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Vou consultar palpites no servidor e alternar as sugestões no campo por alguns segundos. Deseja continuar?',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .withColor(cs.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: () => sheetContext.pop(true),
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check, color: cs.onPrimary),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Consultar palpite',
                          style: Theme.of(context)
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
                  onPressed: () => sheetContext.pop(false),
                  style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Text('Cancelar',
                      style: Theme.of(context)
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
    return res == true;
  }

  void _setNumeroText(String value) {
    _numeroController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    setState(() {});
  }

  Future<void> _palpite() async {
    if (_guessCycling) {
      _stopGuessCycle();
      return;
    }

    if (_guessLoading || _consulting) return;
    final session = context.read<AuthSession>();
    final rifaId = session.selectedRifa?.id;
    if (rifaId == null) return;

    final confirmed = await _confirmPalpiteDialog();
    if (!confirmed || !mounted) return;

    setState(() {
      _guessLoading = true;
      _consultError = null;
    });

    try {
      final guesses = await session.sugerirPalpites(rifaId: rifaId);
      if (!mounted) return;
      if (guesses.isEmpty) {
        setState(() => _guessLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Servidor não retornou palpites.')));
        return;
      }

      _guesses = guesses;
      _guessTick = 0;
      setState(() {
        _guessLoading = false;
        _guessCycling = true;
      });
      _setNumeroText(_guesses.first);
      _numeroFocus.requestFocus();

      _guessTimer?.cancel();
      _guessTimer = Timer.periodic(const Duration(milliseconds: 300), (t) {
        if (!mounted) return;
        final maxTicks = (3000 / 300).round();
        if (_guessTick >= maxTicks) {
          _stopGuessCycle();
          return;
        }
        _guessTick += 1;
        final idx = _guessTick % _guesses.length;
        _setNumeroText(_guesses[idx]);
      });
    } catch (e) {
      debugPrint('SaleEntryPage palpite failed: $e');
      if (!mounted) return;
      setState(() {
        _guessLoading = false;
        _guessCycling = false;
        _consultError = e.toString();
      });
    }
  }

  bool get _canConsult {
    final raw = _numeroController.text.trim();
    return !_consulting && raw.length == 4;
  }

  Future<void> _consultar() async {
    final session = context.read<AuthSession>();
    final rifaId = session.selectedRifa?.id;
    if (rifaId == null) return;

    final numero = _numeroController.text.trim();
    if (numero.length != 4) return;

    setState(() {
      _consulting = true;
      _consultError = null;
    });

    try {
      final res = await session.consultarNumero(rifaId: rifaId, numero: numero);
      if (!mounted) return;
      await _handleConsultaResult(context, numero: numero, result: res);
    } catch (e) {
      debugPrint('SaleEntryPage consultar failed: $e');
      if (!mounted) return;
      setState(() => _consultError = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _consulting = false);
    }
  }

  Future<void> _handleConsultaResult(BuildContext context,
      {required String numero, required ConsultarNumeroResult result}) async {
    if (result.disponivel) {
      final add = await _confirmAddNumberSheet(context, numero: numero);
      if (!mounted) return;
      if (add == true) {
        _addNumber(numero);
        _clearAndFocus();
      }
      return;
    }

    final showSimilar = await _confirmShowSimilarSheet(context,
        numero: numero, semelhantes: result.semelhantes);
    if (!mounted) return;
    if (showSimilar != true) return;

    final chosen =
        await _pickSimilarSheet(context, semelhantes: result.semelhantes);
    if (!mounted) return;
    if (chosen != null) {
      _addNumber(chosen);
      _clearAndFocus();
    }
  }

  void _addNumber(String numero) {
    if (_selected.contains(numero)) return;
    setState(() => _selected.add(numero));
  }

  void _removeNumber(String numero) {
    setState(() => _selected.remove(numero));
  }

  void _clearAndFocus() {
    _numeroController.clear();
    _numeroFocus.requestFocus();
    setState(() {});
  }

  Future<bool?> _confirmAddNumberSheet(BuildContext context,
      {required String numero}) {
    final cs = Theme.of(context).colorScheme;
    return showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (sheetContext) {
        return Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.lg)),
                    child: Icon(Icons.check_circle_outline,
                        color: cs.onPrimaryContainer),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                      child: Text('Número disponível',
                          style: Theme.of(context).textTheme.titleLarge)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'O número $numero está disponível. Deseja incluir na lista?',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .withColor(cs.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: () => sheetContext.pop(true),
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add, color: cs.onPrimary),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Incluir número',
                          style: Theme.of(context)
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
                  onPressed: () => sheetContext.pop(false),
                  style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Text('Cancelar',
                      style: Theme.of(context)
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
  }

  Future<bool?> _confirmShowSimilarSheet(BuildContext context,
      {required String numero, required List<String> semelhantes}) {
    final cs = Theme.of(context).colorScheme;
    final hasSimilar = semelhantes.isNotEmpty;
    return showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (sheetContext) {
        return Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                        color: cs.errorContainer,
                        borderRadius: BorderRadius.circular(AppRadius.lg)),
                    child: Icon(Icons.block, color: cs.onErrorContainer),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                      child: Text('Número indisponível',
                          style: Theme.of(context).textTheme.titleLarge)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                hasSimilar
                    ? 'O número $numero não está disponível. Deseja ver os semelhantes sugeridos?'
                    : 'O número $numero não está disponível e o servidor não retornou semelhantes.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .withColor(cs.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                height: 52,
                child: FilledButton.tonal(
                  onPressed: hasSimilar ? () => sheetContext.pop(true) : null,
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.grid_view_outlined, color: cs.primary),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Ver semelhantes',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.onSurface)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: () => sheetContext.pop(false),
                  style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Text('Entendi',
                      style: Theme.of(context)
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
  }

  Future<String?> _pickSimilarSheet(BuildContext context,
      {required List<String> semelhantes}) {
    final cs = Theme.of(context).colorScheme;
    return showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: false,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (sheetContext) {
        return Padding(
          padding: AppSpacing.paddingXl,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Semelhantes sugeridos',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Toque em um número para incluir na lista.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .withColor(cs.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final n in semelhantes)
                    ActionChip(
                      label: Text(n,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.onSurface)),
                      onPressed: () => sheetContext.pop(n),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                      backgroundColor:
                          cs.surfaceContainerHighest.withValues(alpha: 0.65),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: () => sheetContext.pop(null),
                  style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Text('Fechar',
                      style: Theme.of(context)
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
  }

  Future<void> _openFinalizeSheet() async {
    if (_selected.isEmpty) return;

    final done = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (sheetContext) {
        return _FinalizeSaleSheet(
          numeros: List.of(_selected),
          onConcluded: () => sheetContext.pop(true),
        );
      },
    );

    if (done == true && mounted) {
      setState(() => _selected.clear());
      _clearAndFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Venda registrada com sucesso.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSession>();
    final cs = Theme.of(context).colorScheme;
    final gradient = Theme.of(context).brightness == Brightness.dark
        ? AppVisuals.brandGradientDark
        : AppVisuals.brandGradient;
    final selectedRifa = session.selectedRifa;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendas'),
        leading: IconButton(
          onPressed: () => context.pop(),
          tooltip: 'Voltar',
          icon: Icon(Icons.arrow_back, color: cs.onSurface),
        ),
        actions: [
          IconButton(
            tooltip: 'Selecionar rifa',
            onPressed: () => context.push(AppRoutes.selectRifa),
            icon: Icon(Icons.confirmation_number_outlined, color: cs.onSurface),
          ),
        ],
      ),
      bottomNavigationBar: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: _selected.isEmpty
            ? const SizedBox.shrink()
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                      AppSpacing.md, AppSpacing.xl, AppSpacing.xl),
                  child: SizedBox(
                    height: 56,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _openFinalizeSheet,
                      style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg))),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.point_of_sale_outlined,
                              color: cs.onPrimary),
                          const SizedBox(width: AppSpacing.sm),
                          Text('Finalizar venda',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge!
                                  .withColor(cs.onPrimary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.paddingXl,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: selectedRifa == null
                ? _NoRifaSelectedCard(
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
                      const SizedBox(height: AppSpacing.lg),
                      Container(
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                            gradient: gradient),
                        padding: const EdgeInsets.all(1.2),
                        child: Card(
                          margin: EdgeInsets.zero,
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
                                          color: cs.tertiaryContainer,
                                          borderRadius: BorderRadius.circular(
                                              AppRadius.lg)),
                                      child: Icon(
                                          Icons.confirmation_number_outlined,
                                          color: cs.onTertiaryContainer),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text('Rifa selecionada',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelLarge!
                                                  .withColor(
                                                      cs.onSurfaceVariant)),
                                          const SizedBox(height: AppSpacing.xs),
                                          Text(
                                            '${selectedRifa.descricao} (ID ${selectedRifa.id})',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                Text('Consultar número',
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                const SizedBox(height: AppSpacing.sm),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextField(
                                      controller: _numeroController,
                                      focusNode: _numeroFocus,
                                      onChanged: (_) => setState(() {}),
                                      enabled: !_consulting,
                                      keyboardType: TextInputType.number,
                                      textInputAction: TextInputAction.search,
                                      onSubmitted: (_) =>
                                          _canConsult ? _consultar() : null,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(4),
                                      ],
                                      decoration: InputDecoration(
                                        labelText: 'Número (4 dígitos)',
                                        hintText: '0000',
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: AppSpacing.md,
                                                vertical: 14),
                                        prefixIcon:
                                            Icon(Icons.tag, color: cs.primary),
                                        suffixIcon: _numeroController.text
                                                .trim()
                                                .isEmpty
                                            ? null
                                            : IconButton(
                                                tooltip: 'Limpar',
                                                onPressed: _consulting
                                                    ? null
                                                    : _clearAndFocus,
                                                icon: Icon(Icons.close,
                                                    color: cs.onSurfaceVariant),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: SizedBox(
                                            height: 56,
                                            child: FilledButton.tonal(
                                              onPressed: _canConsult
                                                  ? _consultar
                                                  : null,
                                              style: FilledButton.styleFrom(
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              AppRadius.lg))),
                                              child: _consulting
                                                  ? SizedBox(
                                                      width: 18,
                                                      height: 18,
                                                      child: CircularProgressIndicator
                                                          .adaptive(
                                                              strokeWidth: 2,
                                                              valueColor:
                                                                  AlwaysStoppedAnimation(
                                                                      cs.primary)),
                                                    )
                                                  : FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      alignment:
                                                          Alignment.center,
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(Icons.search,
                                                              color:
                                                                  cs.primary),
                                                          const SizedBox(
                                                              width: AppSpacing
                                                                  .sm),
                                                          Text('Consultar',
                                                              style: Theme.of(
                                                                      context)
                                                                  .textTheme
                                                                  .labelLarge!
                                                                  .withColor(cs
                                                                      .onSurface)),
                                                        ],
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: SizedBox(
                                            height: 56,
                                            child: FilledButton.tonal(
                                              onPressed: _palpite,
                                              style: FilledButton.styleFrom(
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              AppRadius.lg))),
                                              child: _guessLoading
                                                  ? SizedBox(
                                                      width: 18,
                                                      height: 18,
                                                      child: CircularProgressIndicator
                                                          .adaptive(
                                                              strokeWidth: 2,
                                                              valueColor:
                                                                  AlwaysStoppedAnimation(
                                                                      cs.primary)),
                                                    )
                                                  : FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      alignment:
                                                          Alignment.center,
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                              _guessCycling
                                                                  ? Icons
                                                                      .stop_circle_outlined
                                                                  : Icons
                                                                      .auto_awesome,
                                                              color:
                                                                  cs.primary),
                                                          const SizedBox(
                                                              width: AppSpacing
                                                                  .sm),
                                                          Text(
                                                              _guessCycling
                                                                  ? 'Parar'
                                                                  : 'Palpite',
                                                              style: Theme.of(
                                                                      context)
                                                                  .textTheme
                                                                  .labelLarge!
                                                                  .withColor(cs
                                                                      .onSurface)),
                                                        ],
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (_consultError != null) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  Text(_consultError!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium!
                                          .withColor(cs.error)),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Row(
                        children: [
                          Expanded(
                              child: Text('Números selecionados',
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
                            child: Text('${_selected.length}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge!
                                    .withColor(cs.onSurfaceVariant)),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_selected.isEmpty)
                        _EmptySelectedHint()
                      else
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final n in _selected)
                              _SelectedNumberChip(
                                numero: n,
                                onRemove: () => _removeNumber(n),
                              ),
                          ],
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

class PrinterConnectionStatusCard extends StatelessWidget {
  final bool connected;
  final bool isAutoConnecting;
  final String? autoConnectError;
  final VoidCallback onOpenPrinter;
  final VoidCallback onRetry;

  const PrinterConnectionStatusCard({
    super.key,
    required this.connected,
    required this.isAutoConnecting,
    required this.autoConnectError,
    required this.onOpenPrinter,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final statusText = connected
        ? 'Impressora conectada'
        : isAutoConnecting
            ? 'Reconectando à última impressora…'
            : 'Impressora não conectada';

    final statusIcon = connected
        ? Icons.print
        : isAutoConnecting
            ? Icons.sync
            : Icons.print_outlined;

    final statusColor = connected
        ? cs.primary
        : isAutoConnecting
            ? cs.tertiary
            : cs.onSurfaceVariant;

    return Card(
      child: Padding(
        padding: AppSpacing.paddingLg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(statusIcon, color: statusColor),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(statusText, style: textTheme.titleSmall)),
                if (isAutoConnecting)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                  ),
              ],
            ),
            if (autoConnectError != null && !connected) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(autoConnectError!,
                  style: textTheme.bodySmall!.withColor(cs.error)),
            ],
            if (!connected) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: isAutoConnecting ? null : onRetry,
                    icon: Icon(Icons.refresh, color: cs.onSecondaryContainer),
                    label: Text('Tentar reconectar',
                        style: textTheme.labelLarge!
                            .withColor(cs.onSecondaryContainer)),
                  ),
                  OutlinedButton.icon(
                    onPressed: onOpenPrinter,
                    icon: Icon(Icons.settings_bluetooth_outlined,
                        color: cs.primary),
                    label: Text('Escolher impressora',
                        style: textTheme.labelLarge!.withColor(cs.primary)),
                  ),
                ],
              ),
            ]
          ],
        ),
      ),
    );
  }
}

class _NoRifaSelectedCard extends StatelessWidget {
  final VoidCallback onSelect;
  const _NoRifaSelectedCard({required this.onSelect});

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

class _SelectedNumberChip extends StatelessWidget {
  final String numero;
  final VoidCallback onRemove;

  const _SelectedNumberChip({required this.numero, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outline.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(numero, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(width: AppSpacing.sm),
          InkResponse(
            onTap: onRemove,
            radius: 18,
            child: Icon(Icons.close, size: 18, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _EmptySelectedHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(AppRadius.lg)),
              child: Icon(Icons.info_outline, color: cs.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Nenhum número selecionado ainda. Consulte um número e inclua na lista para finalizar a venda.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .withColor(cs.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FinalizeSaleSheet extends StatefulWidget {
  final List<String> numeros;
  final VoidCallback onConcluded;

  const _FinalizeSaleSheet({required this.numeros, required this.onConcluded});

  @override
  State<_FinalizeSaleSheet> createState() => _FinalizeSaleSheetState();
}

class _FinalizeSaleSheetState extends State<_FinalizeSaleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneFormatter = BrPhoneInputFormatter();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final ok = _formKey.currentState?.validate() ?? false;
    if (!ok) return;

    final session = context.read<AuthSession>();
    final rifaId = session.selectedRifa?.id;
    if (rifaId == null) {
      setState(() => _error = 'Selecione uma rifa antes de concluir.');
      return;
    }

    // Validação de impressora antes de registrar venda (como solicitado).
    // Se não estiver conectada, orienta o usuário a conectar primeiro.
    if (!session.printer.isConnected) {
      setState(() => _error =
          'Conecte-se a uma impressora Bluetooth antes de registrar a venda.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final commands = await session.registrarVenda(
        rifaId: rifaId,
        numeros: widget.numeros,
        nomeApostador: _nameController.text.trim(),
        telefoneApostador: _phoneController.text.trim(),
      );

      // Se o backend retornar comandos de impressão, disparar a impressão.
      if (commands.isNotEmpty) {
        try {
          await session.printCommands(commands: commands);
        } catch (e) {
          debugPrint('FinalizeSaleSheet print after sale failed: $e');
          if (!mounted) return;
          setState(() =>
              _error = 'Venda registrada, mas não foi possível imprimir.');
          return;
        }
      }
      if (!mounted) return;
      widget.onConcluded();
    } catch (e) {
      debugPrint('FinalizeSaleSheet submit failed: $e');
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.md, AppSpacing.xl,
          AppSpacing.xl + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Finalizar venda',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Confirme os dados do comprador e conclua.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .withColor(cs.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: AppSpacing.paddingMd,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final n in widget.numeros)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md, vertical: 6),
                          decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(999)),
                          child: Text(n,
                              style: Theme.of(context).textTheme.labelLarge),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _nameController,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nome do apostador',
                  prefixIcon: Icon(Icons.person_outline, color: cs.primary),
                ),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Informe o nome.';
                  if (t.length < 2) return 'Nome muito curto.';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                  _phoneFormatter
                ],
                decoration: InputDecoration(
                  labelText: 'Telefone do apostador',
                  hintText: 'DDD + número',
                  prefixIcon: Icon(Icons.phone_outlined, color: cs.primary),
                ),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Informe o telefone.';
                  if (t.length < 8) return 'Telefone inválido.';
                  return null;
                },
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(_error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium!
                        .withColor(cs.error)),
                if (_error!.contains('impressora')) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        context.pop();
                        context.push(AppRoutes.printerTest);
                      },
                      icon: Icon(Icons.print_outlined, color: cs.primary),
                      label: Text('Abrir conexão com impressora',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.primary)),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: _loading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator.adaptive(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(cs.onPrimary)),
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
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: _loading ? null : () => context.pop(),
                  style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Text('Cancelar',
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge!
                          .withColor(cs.primary)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
