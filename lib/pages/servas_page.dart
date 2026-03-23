import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/models/serva.dart';
import 'package:unio_da_sorte/models/serva_disponibilidade.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class ServasPage extends StatefulWidget {
  const ServasPage({super.key});

  @override
  State<ServasPage> createState() => _ServasPageState();
}

class _ServasPageState extends State<ServasPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  bool _loadingList = true;
  String? _listError;
  List<Serva> _servas = const [];

  final _numeroCtrl = TextEditingController();
  final _numeroFocus = FocusNode();

  bool _verificando = false;
  String? _verificarError;
  List<ServaDisponibilidadeItem>? _disponibilidade;
  final Set<int> _selectedModeloIds = <int>{};

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _loadList();
  }

  @override
  void dispose() {
    _tab.dispose();
    _numeroCtrl.dispose();
    _numeroFocus.dispose();
    super.dispose();
  }

  Future<void> _loadList() async {
    setState(() {
      _loadingList = true;
      _listError = null;
    });

    try {
      final servas = await context.read<AuthSession>().listarServas();
      if (!mounted) return;
      setState(() {
        _servas = servas;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _listError = e.toString();
      });
    } finally {
      if (!mounted) return;
      setState(() => _loadingList = false);
    }
  }

  String _numeroNormalized() => _numeroCtrl.text.trim();

  Future<void> _verificar() async {
    final numero = _numeroNormalized();
    if (numero.isEmpty) {
      setState(() {
        _verificarError = 'Informe o número para verificar.';
        _disponibilidade = null;
        _selectedModeloIds.clear();
      });
      _numeroFocus.requestFocus();
      return;
    }

    setState(() {
      _verificando = true;
      _verificarError = null;
      _disponibilidade = null;
      _selectedModeloIds.clear();
    });

    try {
      final res =
          await context.read<AuthSession>().verificarServa(numero: numero);
      if (!mounted) return;
      setState(() {
        _disponibilidade = res;
        for (final item in res) {
          if (item.disponivel) _selectedModeloIds.add(item.rifaModeloId);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verificarError = e.toString();
      });
    } finally {
      if (!mounted) return;
      setState(() => _verificando = false);
    }
  }

  Future<void> _cadastrar() async {
    final numero = _numeroNormalized();
    if (numero.isEmpty) return;

    final modeloIds = _selectedModeloIds.toList()..sort();
    if (modeloIds.isEmpty) {
      setState(
          () => _verificarError = 'Selecione ao menos um modelo disponível.');
      return;
    }

    setState(() => _saving = true);
    try {
      await context
          .read<AuthSession>()
          .cadastrarServa(numero: numero, modeloIds: modeloIds);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Serva cadastrada para $numero (${modeloIds.length} modelo(s)).')),
      );

      setState(() {
        _disponibilidade = null;
        _selectedModeloIds.clear();
        _verificarError = null;
        _numeroCtrl.clear();
      });

      await _loadList();
      if (!mounted) return;
      _tab.animateTo(0);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Falha ao cadastrar: $e')));
    } finally {
      if (!mounted) return;
      setState(() => _saving = false);
    }
  }

  Future<void> _confirmExcluir(
      {required String numero, required List<ServaModelo> modelos}) async {
    final cs = Theme.of(context).colorScheme;
    final toDelete = <int>{};

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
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
                        child: Icon(Icons.delete_outline,
                            color: cs.onErrorContainer),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Excluir serva',
                                style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Selecione quais modelos deseja liberar para o número $numero.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium!
                                  .withColor(cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      IconButton(
                        tooltip: 'Selecionar tudo',
                        onPressed: () {
                          setSheetState(() {
                            toDelete
                              ..clear()
                              ..addAll(modelos.map((m) => m.rifaModeloId));
                          });
                        },
                        icon: Icon(Icons.select_all, color: cs.primary),
                      ),
                      IconButton(
                        tooltip: 'Limpar seleção',
                        onPressed: () => setSheetState(() => toDelete.clear()),
                        icon: Icon(Icons.clear_all, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: modelos.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Text(
                              'Nenhum modelo encontrado para este número. Se isso estiver errado, pode ser que o backend esteja retornando a chave em outro formato — me envie um exemplo completo do /listarservas para esse número.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium!
                                  .withColor(cs.onSurfaceVariant),
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final maxH = constraints.maxHeight.isFinite
                                  ? constraints.maxHeight
                                  : MediaQuery.sizeOf(context).height;
                              return ConstrainedBox(
                                constraints:
                                    BoxConstraints(maxHeight: maxH * 0.45),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  padding: EdgeInsets.zero,
                                  itemCount: modelos.length,
                                  separatorBuilder: (_, __) => Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: cs.outlineVariant
                                          .withValues(alpha: 0.35)),
                                  itemBuilder: (context, i) {
                                    final m = modelos[i];
                                    return CheckboxListTile(
                                      value: toDelete.contains(m.rifaModeloId),
                                      onChanged: (v) {
                                        setSheetState(() {
                                          final id = m.rifaModeloId;
                                          if (v == true) {
                                            toDelete.add(id);
                                          } else {
                                            toDelete.remove(id);
                                          }
                                        });
                                      },
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      title: Text(
                                        (m.rifaModeloEmpresa.isNotEmpty
                                                ? m.rifaModeloEmpresa
                                                : (m.rifaModeloDescricao
                                                        .isNotEmpty
                                                    ? m.rifaModeloDescricao
                                                    : 'Modelo ${m.rifaModeloId}'))
                                            .trim(),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: m.rifaModeloDescricao.isEmpty
                                          ? null
                                          : Text(m.rifaModeloDescricao,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: toDelete.isEmpty
                          ? null
                          : () async {
                              context.pop();
                              await _excluir(
                                  numero: numero,
                                  modeloIds: toDelete.toList()..sort());
                            },
                      style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg))),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.delete_outline, color: cs.onPrimary),
                          const SizedBox(width: AppSpacing.sm),
                          Text('Excluir selecionados',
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
                      onPressed: () => context.pop(),
                      style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.lg))),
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
      },
    );
  }

  Future<void> _excluir(
      {required String numero, required List<int> modeloIds}) async {
    setState(() => _saving = true);
    try {
      await context
          .read<AuthSession>()
          .excluirServa(numero: numero, modeloIds: modeloIds);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Serva removida: $numero (${modeloIds.length} modelo(s)).')));
      await _loadList();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Falha ao excluir: $e')));
    } finally {
      if (!mounted) return;
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Cadastro de Servas',
          style: TextStyle(color: cs.surface),
        ),
        backgroundColor: cs.primary,
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Listagem'),
            Tab(text: 'Cadastrar'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: _saving ? null : _loadList,
            icon: Icon(Icons.refresh, color: cs.onSurface),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            TabBarView(
              controller: _tab,
              children: [
                ServasListTab(
                  loading: _loadingList,
                  error: _listError,
                  servas: _servas,
                  onRefresh: _loadList,
                  onExcluir: (serva) => _confirmExcluir(
                      numero: serva.numero, modelos: serva.modelos),
                ),
                ServasCreateTab(
                  numeroController: _numeroCtrl,
                  numeroFocusNode: _numeroFocus,
                  verificando: _verificando,
                  verificarError: _verificarError,
                  disponibilidade: _disponibilidade,
                  selectedModeloIds: _selectedModeloIds,
                  onVerificar: _verificar,
                  onCadastrar: _saving ? null : _cadastrar,
                  onToggleModelo: (id, selected) {
                    setState(() {
                      if (selected) {
                        _selectedModeloIds.add(id);
                      } else {
                        _selectedModeloIds.remove(id);
                      }
                    });
                  },
                ),
              ],
            ),
            if (_saving)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: 1,
                    child: Container(
                      color: cs.surface.withValues(alpha: 0.55),
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ServasListTab extends StatelessWidget {
  final bool loading;
  final String? error;
  final List<Serva> servas;
  final Future<void> Function() onRefresh;
  final void Function(Serva serva) onExcluir;

  const ServasListTab({
    super.key,
    required this.loading,
    required this.error,
    required this.servas,
    required this.onRefresh,
    required this.onExcluir,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    Widget child;
    if (loading) {
      child = const _ServasLoading();
    } else if (error != null) {
      child = _ServasError(message: error!, onRetry: onRefresh);
    } else if (servas.isEmpty) {
      child = const _ServasEmpty();
    } else {
      child = ListView.separated(
        padding: AppSpacing.paddingXl,
        itemCount: servas.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          final serva = servas[index];
          return ServaCard(serva: serva, onExcluir: () => onExcluir(serva));
        },
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: cs.primary,
      child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200), child: child),
    );
  }
}

class ServaCard extends StatelessWidget {
  final Serva serva;
  final VoidCallback onExcluir;

  const ServaCard({super.key, required this.serva, required this.onExcluir});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: AppSpacing.paddingLg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: cs.tertiaryContainer.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Icon(Icons.bookmark_added_outlined,
                      color: cs.onTertiaryContainer),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Número',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.onSurfaceVariant)),
                      const SizedBox(height: AppSpacing.xs),
                      Text(serva.numero,
                          style: Theme.of(context).textTheme.headlineSmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Excluir',
                  onPressed: onExcluir,
                  icon: Icon(Icons.delete_outline, color: cs.error),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final m in serva.modelos)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.style_outlined,
                            size: 16, color: cs.secondary),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            (m.rifaModeloEmpresa.isNotEmpty
                                    ? m.rifaModeloEmpresa
                                    : (m.rifaModeloDescricao.isNotEmpty
                                        ? m.rifaModeloDescricao
                                        : 'Modelo ${m.rifaModeloId}'))
                                .trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge!
                                .withColor(cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ServasCreateTab extends StatelessWidget {
  final TextEditingController numeroController;
  final FocusNode numeroFocusNode;
  final bool verificando;
  final String? verificarError;
  final List<ServaDisponibilidadeItem>? disponibilidade;
  final Set<int> selectedModeloIds;
  final VoidCallback onVerificar;
  final VoidCallback? onCadastrar;
  final void Function(int id, bool selected) onToggleModelo;

  const ServasCreateTab({
    super.key,
    required this.numeroController,
    required this.numeroFocusNode,
    required this.verificando,
    required this.verificarError,
    required this.disponibilidade,
    required this.selectedModeloIds,
    required this.onVerificar,
    required this.onCadastrar,
    required this.onToggleModelo,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasResult = disponibilidade != null;

    return SingleChildScrollView(
      padding: AppSpacing.paddingXl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: Theme.of(context).brightness == Brightness.dark
                  ? AppVisuals.brandGradientDark
                  : AppVisuals.brandGradient,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            padding: const EdgeInsets.all(1.2),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: AppSpacing.paddingXl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Verificar disponibilidade',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Digite o número e veja em quais modelos ele está disponível para reservar como serva.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .withColor(cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextField(
                      controller: numeroController,
                      focusNode: numeroFocusNode,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11)
                      ],
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => onVerificar(),
                      decoration: InputDecoration(
                        labelText: 'Número',
                        hintText: 'Ex.: 1588',
                        prefixIcon: Icon(Icons.confirmation_number_outlined,
                            color: cs.primary),
                        filled: true,
                        fillColor:
                            cs.surfaceContainerHighest.withValues(alpha: 0.45),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                            borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      height: 52,
                      child: FilledButton.tonal(
                        onPressed: verificando ? null : onVerificar,
                        style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.lg))),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (verificando)
                              SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2.4, color: cs.primary))
                            else
                              Icon(Icons.search, color: cs.primary),
                            const SizedBox(width: AppSpacing.sm),
                            Text('Verificar',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge!
                                    .withColor(cs.onSurface)),
                          ],
                        ),
                      ),
                    ),
                    if (verificarError != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      _InlinePanel(
                        icon: Icons.error_outline,
                        toneColor: cs.errorContainer,
                        iconColor: cs.onErrorContainer,
                        text: verificarError!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: !hasResult
                ? const SizedBox.shrink()
                : DisponibilidadeCard(
                    items: disponibilidade!,
                    selectedModeloIds: selectedModeloIds,
                    onToggle: onToggleModelo,
                    onCadastrar: onCadastrar,
                  ),
          ),
        ],
      ),
    );
  }
}

class DisponibilidadeCard extends StatelessWidget {
  final List<ServaDisponibilidadeItem> items;
  final Set<int> selectedModeloIds;
  final void Function(int id, bool selected) onToggle;
  final VoidCallback? onCadastrar;

  const DisponibilidadeCard({
    super.key,
    required this.items,
    required this.selectedModeloIds,
    required this.onToggle,
    required this.onCadastrar,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final disponiveis = items.where((e) => e.disponivel).toList();
    final indisponiveis = items.where((e) => !e.disponivel).toList();
    final numero = items.isEmpty ? '' : items.first.numero;

    return Card(
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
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
                  child: Icon(Icons.rule_outlined, color: cs.primary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Resultado',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        numero.isEmpty
                            ? 'Disponibilidade por modelo'
                            : 'Número $numero • Disponibilidade por modelo',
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
            if (disponiveis.isEmpty)
              _InlinePanel(
                icon: Icons.block_outlined,
                toneColor: cs.errorContainer,
                iconColor: cs.onErrorContainer,
                text:
                    'Nenhum modelo está disponível para reservar esse número.',
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Column(
                  children: [
                    for (final item in disponiveis)
                      CheckboxListTile(
                        value: selectedModeloIds.contains(item.rifaModeloId),
                        onChanged: (v) =>
                            onToggle(item.rifaModeloId, v == true),
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(item.rifaModeloDescricao,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                            'ID ${item.rifaModeloId} • ${item.rifaModeloEmpresa}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        secondary:
                            Icon(Icons.check_circle, color: AppVisuals.success),
                      ),
                  ],
                ),
              ),
            if (indisponiveis.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text('Indisponíveis (${indisponiveis.length})',
                    style: Theme.of(context).textTheme.titleMedium),
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.30),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Column(
                      children: [
                        for (final item in indisponiveis)
                          ListTile(
                            leading: Icon(Icons.do_not_disturb_on_outlined,
                                color: cs.onSurfaceVariant),
                            title: Text(item.rifaModeloDescricao,
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                'ID ${item.rifaModeloId} • ${item.rifaModeloEmpresa}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: onCadastrar,
                style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.lg))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bookmark_add_outlined, color: cs.onPrimary),
                    const SizedBox(width: AppSpacing.sm),
                    Text('Cadastrar serva',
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
    );
  }
}

class _InlinePanel extends StatelessWidget {
  final IconData icon;
  final Color toneColor;
  final Color iconColor;
  final String text;

  const _InlinePanel({
    required this.icon,
    required this.toneColor,
    required this.iconColor,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
          color: toneColor, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        children: [
          Icon(icon, color: iconColor),
          const SizedBox(width: AppSpacing.md),
          Expanded(
              child: Text(text,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .withColor(iconColor))),
        ],
      ),
    );
  }
}

class _ServasLoading extends StatelessWidget {
  const _ServasLoading();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppSpacing.paddingXl,
      children: const [
        SizedBox(height: 120),
        Center(child: CircularProgressIndicator()),
      ],
    );
  }
}

class _ServasEmpty extends StatelessWidget {
  const _ServasEmpty();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: AppSpacing.paddingXl,
      children: [
        const SizedBox(height: 80),
        Icon(Icons.bookmark_border, size: 56, color: cs.onSurfaceVariant),
        const SizedBox(height: AppSpacing.lg),
        Text('Nenhuma serva cadastrada',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Use a aba “Cadastrar” para verificar um número e reservar nos modelos disponíveis.',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium!
              .withColor(cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ServasError extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ServasError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: AppSpacing.paddingXl,
      children: [
        const SizedBox(height: 70),
        Icon(Icons.cloud_off_outlined, size: 56, color: cs.onSurfaceVariant),
        const SizedBox(height: AppSpacing.lg),
        Text('Não foi possível carregar',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(message,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium!
                .withColor(cs.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          height: 52,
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
                        .withColor(cs.onSurface)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
