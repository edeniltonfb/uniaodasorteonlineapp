import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/models/rifa.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class RifaSelectionPage extends StatefulWidget {
  const RifaSelectionPage({super.key});

  @override
  State<RifaSelectionPage> createState() => _RifaSelectionPageState();
}

class _RifaSelectionPageState extends State<RifaSelectionPage> {
  bool _loading = true;
  String? _error;
  List<Rifa> _rifas = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = context.read<AuthSession>();
      final rifas = await session.listRifas();
      if (!mounted) return;
      setState(() => _rifas = rifas);
    } catch (e) {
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

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Selecionar rifa',
          style: TextStyle(color: cs.surface),
        ),
        backgroundColor: cs.primary,
        actions: [
          IconButton(
            tooltip: 'Recarregar',
            onPressed: _loading ? null : _load,
            icon: Icon(Icons.refresh, color: cs.onSurface),
          ),
        ],
      ),
      body: Padding(
        padding: AppSpacing.paddingXl,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: _loading
              ? const _RifaSelectionLoading()
              : _error != null
                  ? _RifaSelectionError(message: _error!, onRetry: _load)
                  : _rifas.isEmpty
                      ? const _RifaSelectionEmpty()
                      : RefreshIndicator.adaptive(
                          onRefresh: _load,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _rifas.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (context, index) {
                              final rifa = _rifas[index];
                              final selected =
                                  session.selectedRifa?.id == rifa.id;
                              return _RifaListTile(
                                rifa: rifa,
                                selected: selected,
                                onTap: () async {
                                  if (selected) {
                                    if (context.mounted) context.pop();
                                    return;
                                  }

                                  try {
                                    await context
                                        .read<AuthSession>()
                                        .selectRifa(rifa);
                                    if (context.mounted) context.pop();
                                  } catch (e) {
                                    debugPrint('Failed to select rifa: $e');
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              'Não foi possível selecionar a rifa.')),
                                    );
                                  }
                                },
                              );
                            },
                          ),
                        ),
        ),
      ),
    );
  }
}

class _RifaListTile extends StatelessWidget {
  final Rifa rifa;
  final bool selected;
  final VoidCallback onTap;

  const _RifaListTile(
      {required this.rifa, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final statusColor = switch (rifa.situacao.toLowerCase().trim()) {
      'finalizado' => cs.tertiary,
      'em andamento' => cs.primary,
      _ => cs.secondary,
    };

    return Material(
      color:
          selected ? cs.primaryContainer.withValues(alpha: 0.35) : cs.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.confirmation_number_outlined,
                    color: statusColor),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rifa.descricao,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _Pill(
                            label: 'ID ${rifa.id}',
                            icon: Icons.tag,
                            color: cs.onSurfaceVariant),
                        _Pill(
                            label: rifa.tipo,
                            icon: Icons.category_outlined,
                            color: cs.onSurfaceVariant),
                        _Pill(
                            label: rifa.dataSorteioFormatada,
                            icon: Icons.event_outlined,
                            color: cs.onSurfaceVariant),
                      ],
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
                        horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      rifa.situacao,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium!
                          .withColor(statusColor),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Icon(selected ? Icons.check_circle : Icons.chevron_right,
                      color: selected ? cs.primary : cs.onSurfaceVariant),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _Pill({required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpacing.xs),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium!.withColor(color)),
        ],
      ),
    );
  }
}

class _RifaSelectionLoading extends StatelessWidget {
  const _RifaSelectionLoading();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        return Container(
          height: 84,
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        );
      },
    );
  }
}

class _RifaSelectionError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _RifaSelectionError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Card(
          child: Padding(
            padding: AppSpacing.paddingXl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_outlined, size: 38, color: cs.error),
                const SizedBox(height: AppSpacing.md),
                Text('Não foi possível carregar as rifas',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg))),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.refresh, color: cs.onPrimary),
                        const SizedBox(width: AppSpacing.sm),
                        Text('Tentar novamente',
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

class _RifaSelectionEmpty extends StatelessWidget {
  const _RifaSelectionEmpty();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 40, color: cs.onSurfaceVariant),
          const SizedBox(height: AppSpacing.md),
          Text('Nenhuma rifa encontrada',
              style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
