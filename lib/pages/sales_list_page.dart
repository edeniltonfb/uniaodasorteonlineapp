import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/models/relacao_vendas.dart';
import 'package:unio_da_sorte/models/venda.dart';
import 'package:unio_da_sorte/nav.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class SalesListPage extends StatefulWidget {
  const SalesListPage({super.key});

  @override
  State<SalesListPage> createState() => _SalesListPageState();
}

class _SalesListPageState extends State<SalesListPage> {
  bool _loading = true;
  String? _error;
  RelacaoVendas? _relacao;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = context.read<AuthSession>();
    final rifaId = session.selectedRifa?.id;

    if (rifaId == null) {
      setState(() {
        _loading = false;
        _error = null;
        _relacao = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final relacao = await session.fetchRelacaoVendas(rifaId: rifaId);
      if (!mounted) return;
      setState(() => _relacao = relacao);
    } catch (e) {
      debugPrint('SalesListPage load failed: $e');
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSession>();
    final cs = Theme.of(context).colorScheme;
    final selectedRifa = session.selectedRifa;

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Relação de Vendas',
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
            tooltip: 'Recarregar',
            onPressed: _loading ? null : _load,
            icon: Icon(Icons.refresh, color: cs.surface),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: selectedRifa == null
                ? _NoRifaSelected(
                    onSelect: () => context.push(AppRoutes.selectRifa))
                : _loading
                    ? const _SalesLoading()
                    : _error != null
                        ? _SalesError(message: _error!, onRetry: _load)
                        : _relacao == null
                            ? _SalesError(
                                message: 'Não foi possível carregar os dados.',
                                onRetry: _load)
                            : _SalesLoaded(
                                relacao: _relacao!, onRefresh: _load),
          ),
        ),
      ),
    );
  }
}

class _NoRifaSelected extends StatelessWidget {
  final VoidCallback onSelect;
  const _NoRifaSelected({required this.onSelect});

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
                  'Para ver a relação de vendas, primeiro escolha a rifa em que você vai operar.',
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

class _SalesLoaded extends StatelessWidget {
  final RelacaoVendas relacao;
  final Future<void> Function() onRefresh;

  const _SalesLoaded({required this.relacao, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSession>();
    final rifaId = session.selectedRifa?.id;
    final cs = Theme.of(context).colorScheme;

    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _RifaSummaryCard(relacao: relacao),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                  child: Text('Vendas',
                      style: Theme.of(context).textTheme.titleLarge)),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: 6),
                decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999)),
                child: Text('${relacao.vendas.length}',
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge!
                        .withColor(cs.onSurfaceVariant)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (relacao.vendas.isEmpty)
            _SalesEmpty()
          else
            ...relacao.vendas.map(
              (v) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _VendaCard(
                  venda: v,
                  rifaId: rifaId,
                  onChanged: onRefresh,
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }
}

class _RifaSummaryCard extends StatelessWidget {
  final RelacaoVendas relacao;
  const _RifaSummaryCard({required this.relacao});

  String _money(double v) {
    final s = v.toStringAsFixed(2).replaceAll('.', ',');
    return 'R\$ $s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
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
                      borderRadius: BorderRadius.circular(AppRadius.lg)),
                  child: Icon(Icons.receipt_long_outlined,
                      color: cs.onTertiaryContainer),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(relacao.titulo.isEmpty ? 'Rifa' : relacao.titulo,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        relacao.dataRifa.isEmpty
                            ? 'Data não informada'
                            : 'Sorteio: ${relacao.dataRifa}',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium!
                            .withColor(cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _KpiPill(
                    icon: Icons.trending_up,
                    label: 'Arrecadação',
                    value: _money(relacao.arrecadacao)),
                _KpiPill(
                    icon: Icons.percent,
                    label: 'Comissão',
                    value: _money(relacao.comissao)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _KpiPill(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.md),
      decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium!
                      .withColor(cs.onSurfaceVariant)),
              const SizedBox(height: AppSpacing.xs),
              Text(value, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ],
      ),
    );
  }
}

class _VendaCard extends StatefulWidget {
  final Venda venda;
  final int? rifaId;
  final Future<void> Function() onChanged;

  const _VendaCard(
      {required this.venda, required this.rifaId, required this.onChanged});

  @override
  State<_VendaCard> createState() => _VendaCardState();
}

class _VendaCardState extends State<_VendaCard> {
  bool _busy = false;

  String _money(double v) {
    final s = v.toStringAsFixed(2).replaceAll('.', ',');
    return 'R\$ $s';
  }

  Future<void> _run(Future<void> Function(AuthSession session) fn) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final session = context.read<AuthSession>();
      await fn(session);
      await widget.onChanged();
    } catch (e) {
      debugPrint('SalesListPage action failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelar() async {
    final rifaId = widget.rifaId;
    if (rifaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selecione uma rifa primeiro.')));
      return;
    }

    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cancelar venda?',
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Essa ação vai cancelar a venda ID ${widget.venda.vendaOnlineId}.',
                  style: Theme.of(ctx)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton.tonal(
                          onPressed: () => ctx.pop(false),
                          style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.lg))),
                          child: Text('Voltar',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge!
                                  .withColor(cs.primary)),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: () => ctx.pop(true),
                          style: FilledButton.styleFrom(
                              backgroundColor: cs.error,
                              shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.lg))),
                          child: Text('Cancelar',
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge!
                                  .withColor(cs.onError)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (ok != true) return;

    await _run((session) => session.cancelarVenda(
        rifaId: rifaId, vendaOnlineId: widget.venda.vendaOnlineId));
  }

  Future<void> _solicitarReimpressao() => _run((session) =>
      session.solicitarReimpressao(vendaOnlineId: widget.venda.vendaOnlineId));

  Future<void> _reimprimir() async {
    await _run((session) async {
      final commands = await session.reimprimirBilhete(
          vendaOnlineId: widget.venda.vendaOnlineId);
      if (commands.isEmpty) {
        debugPrint('reimprimirBilhete returned empty commands');
        return;
      }
      await session.printCommands(commands: commands);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final venda = widget.venda;

    final isCancelada =
        venda.cancelada || venda.statusVenda.toUpperCase() == 'C';
    final statusColor = isCancelada ? cs.error : cs.primary;
    final statusBg = isCancelada ? cs.errorContainer : cs.primaryContainer;
    final statusFg = isCancelada ? cs.onErrorContainer : cs.onPrimaryContainer;

    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: null,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14)),
                    child: Icon(
                        isCancelada
                            ? Icons.block_outlined
                            : Icons.check_circle_outline,
                        color: statusColor),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          venda.cliente.isEmpty ? 'Cliente' : venda.cliente,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          venda.telefone.isEmpty
                              ? 'Telefone não informado'
                              : venda.telefone,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall!
                              .withColor(cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm, vertical: 6),
                        decoration: BoxDecoration(
                            color: statusBg.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(999)),
                        child: Text(
                          venda.statusVendaLabel,
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium!
                              .withColor(statusFg),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(_money(venda.valor),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium!
                              .withColor(cs.onSurface)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _MetaChip(
                      icon: Icons.tag, label: 'ID ${venda.vendaOnlineId}'),
                  _MetaChip(
                      icon: Icons.print_outlined,
                      label: venda.statusImpressaoLabel),
                  if (venda.numeros.isNotEmpty)
                    _MetaChip(
                        icon: Icons.confirmation_number_outlined,
                        label: '${venda.numeros.length} número(s)'),
                ],
              ),
              if (venda.canCancel ||
                  venda.canSolicitarReimpressao ||
                  venda.canReimprimir) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (venda.canCancel)
                      SizedBox(
                        height: 44,
                        child: FilledButton.tonal(
                          onPressed: _busy ? null : _cancelar,
                          style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999))),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.block_outlined,
                                  color: cs.error, size: 18),
                              const SizedBox(width: AppSpacing.xs),
                              Text('Cancelar',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge!
                                      .withColor(cs.error)),
                            ],
                          ),
                        ),
                      ),
                    if (venda.canSolicitarReimpressao)
                      SizedBox(
                        height: 44,
                        child: FilledButton.tonal(
                          onPressed: _busy ? null : _solicitarReimpressao,
                          style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999))),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.refresh, color: cs.primary, size: 18),
                              const SizedBox(width: AppSpacing.xs),
                              Text('Solicitar reimpressão',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge!
                                      .withColor(cs.primary)),
                            ],
                          ),
                        ),
                      ),
                    if (venda.canReimprimir)
                      SizedBox(
                        height: 44,
                        child: FilledButton(
                          onPressed: _busy ? null : _reimprimir,
                          style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999))),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.print, color: cs.onPrimary, size: 18),
                              const SizedBox(width: AppSpacing.xs),
                              Text('Reimprimir',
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
              ],
              if (venda.numeros.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: venda.numeros
                      .take(32)
                      .map((n) => _NumberChip(number: n))
                      .toList(growable: false),
                ),
                if (venda.numeros.length > 32) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Mostrando 32 de ${venda.numeros.length} números',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall!
                        .withColor(cs.onSurfaceVariant),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
      decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: AppSpacing.xs),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium!
                  .withColor(cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _NumberChip extends StatelessWidget {
  final String number;
  const _NumberChip({required this.number});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
      decoration: BoxDecoration(
          color: cs.primaryContainer.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(999)),
      child: Text(number,
          style: Theme.of(context)
              .textTheme
              .labelMedium!
              .withColor(cs.onPrimaryContainer)),
    );
  }
}

class _SalesEmpty extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 38, color: cs.onSurfaceVariant),
            const SizedBox(height: AppSpacing.md),
            Text('Nenhuma venda encontrada',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Quando houver vendas para essa rifa, elas aparecerão aqui.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .withColor(cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalesLoading extends StatelessWidget {
  const _SalesLoading();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    Widget skel({double h = 18, double w = double.infinity}) => Container(
          height: h,
          width: w,
          decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(999)),
        );

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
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
                          color: cs.surfaceContainerHighest
                              .withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(AppRadius.lg)),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          skel(h: 18, w: 220),
                          const SizedBox(height: AppSpacing.sm),
                          skel(h: 14, w: 160),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(child: skel(h: 56)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: skel(h: 56)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        ...List.generate(
          5,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppRadius.lg)),
            ),
          ),
        ),
      ],
    );
  }
}

class _SalesError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SalesError({required this.message, required this.onRetry});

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
                Icon(Icons.cloud_off_outlined, size: 38, color: cs.error),
                const SizedBox(height: AppSpacing.md),
                Text('Erro ao carregar vendas',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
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
                  child: FilledButton.tonal(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg))),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.refresh, color: cs.primary),
                        const SizedBox(width: AppSpacing.sm),
                        Text('Tentar novamente',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge!
                                .withColor(cs.primary)),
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
