import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/nav.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _requireValidation(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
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
                        color: cs.tertiaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.md)),
                    child: Icon(Icons.verified_user_outlined,
                        color: cs.onTertiaryContainer),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Validação necessária',
                            style: Theme.of(ctx).textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                            'Valide seu WhatsApp para liberar Servas e Vendas.',
                            style: Theme.of(ctx)
                                .textTheme
                                .bodyMedium!
                                .withColor(cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    context.push(AppRoutes.whatsappValidation);
                  },
                  style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_outlined, color: cs.onPrimary),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Validar agora',
                          style: Theme.of(ctx)
                              .textTheme
                              .labelLarge!
                              .withColor(cs.onPrimary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthSession>();
    final mustValidate = !session.isWhatsappValidado;
    final cs = Theme.of(context).colorScheme;
    final gradient = Theme.of(context).brightness == Brightness.dark
        ? AppVisuals.brandGradientDark
        : AppVisuals.brandGradient;
    final selectedRifa = session.selectedRifa;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: cs.primary,
        title: Text(
          'União da Sorte',
          style: TextStyle(color: cs.surface),
        ),
        actions: [
          IconButton(
            tooltip: 'Sair',
            onPressed: () async {
              await context.read<AuthSession>().logout();
              if (context.mounted) context.go('/login');
            },
            icon: Icon(Icons.logout, color: cs.surface),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.paddingMd,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        Text('Bem-vindo,',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium!
                                .withColor(cs.onSurfaceVariant)),
                        const SizedBox(height: AppSpacing.xs),
                        Text(session.user?.name ?? '-',
                            style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: AppSpacing.lg),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            _InfoChip(
                                icon: Icons.person_outline,
                                label:
                                    'Perfil: ${session.user?.profile ?? '-'}'),
                            /* _InfoChip(
                                icon: Icons.key_outlined,
                                label:
                                    'Senha alterada: ${session.user?.senhaAlterada == true ? 'Sim' : 'Não'}'),*/
                            _InfoChip(
                                icon: Icons.tag,
                                label:
                                    'UserId: ${session.user?.userId ?? '-'}'),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.md),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest
                                .withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.confirmation_number_outlined,
                                      color: cs.primary),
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
                                          selectedRifa == null
                                              ? 'Nenhuma'
                                              : '${selectedRifa.descricao} - ${selectedRifa.dataSorteioFormatada}',
                                          maxLines: 2,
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
                              const SizedBox(height: AppSpacing.md),
                              FilledButton.tonal(
                                onPressed: () =>
                                    context.push(AppRoutes.selectRifa),
                                style: FilledButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                            AppRadius.lg))),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.search, color: cs.primary),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text('Selecionar',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge!
                                            .withColor(cs.onSurface)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text('Funcionalidades',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.25,
                children: [
                  HomeFeatureTile(
                    title: 'Vendas',
                    subtitle: mustValidate
                        ? 'Bloqueado: valide seu WhatsApp'
                        : 'Consultar números e registrar venda',
                    onTap: () => mustValidate
                        ? _requireValidation(context)
                        : context.push(AppRoutes.salesEntry),
                  ),
                  HomeFeatureTile(
                    title: 'Selecionar rifa',
                    subtitle: 'Escolha a rifa para operar',
                    onTap: () => context.push(AppRoutes.selectRifa),
                  ),
                  HomeFeatureTile(
                    title: 'Relação de vendas',
                    subtitle: mustValidate
                        ? 'Bloqueado: valide seu WhatsApp'
                        : 'Listar vendas da rifa selecionada',
                    onTap: () => mustValidate
                        ? _requireValidation(context)
                        : context.push(AppRoutes.salesList),
                  ),
                  HomeFeatureTile(
                    title: 'Servas',
                    subtitle: mustValidate
                        ? 'Bloqueado: valide seu WhatsApp'
                        : 'Reservar números e gerenciar exclusões',
                    onTap: () => mustValidate
                        ? _requireValidation(context)
                        : context.push(AppRoutes.servas),
                  ),
                  HomeFeatureTile(
                    title: 'Alterar senha',
                    subtitle: 'Atualize a senha do usuário',
                    onTap: () => context.push(AppRoutes.changePassword),
                  ),
                  HomeFeatureTile(
                    title: 'Testar impressora',
                    subtitle: 'Enviar impressão via Bluetooth',
                    onTap: () => context.push(AppRoutes.printerTest),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChangePasswordRecommendationSheet extends StatelessWidget {
  final VoidCallback onChangeNow;
  final VoidCallback onLater;

  const ChangePasswordRecommendationSheet({
    super.key,
    required this.onChangeNow,
    required this.onLater,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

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
                  color: cs.tertiaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Icon(Icons.security_outlined,
                    color: cs.onTertiaryContainer),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recomendação de segurança',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Detectamos que sua senha ainda não foi alterada. É recomendado alterar agora para maior segurança.',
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
          const SizedBox(height: AppSpacing.xl),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: onChangeNow,
              style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg))),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.password_outlined, color: cs.onPrimary),
                  const SizedBox(width: AppSpacing.sm),
                  Text('Alterar agora',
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
              onPressed: onLater,
              style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg))),
              child: Text('Depois',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge!
                      .withColor(cs.primary)),
            ),
          ),
        ],
      ),
    );
  }
}

class HomeFeatureTile extends StatefulWidget {
  // final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const HomeFeatureTile({
    super.key,
    // required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<HomeFeatureTile> createState() => _HomeFeatureTileState();
}

class _HomeFeatureTileState extends State<HomeFeatureTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        scale: _pressed ? 0.985 : 1,
        child: Card(
          child: Padding(
            padding: AppSpacing.paddingLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  widget.subtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Text('Abrir',
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge!
                            .withColor(cs.primary)),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(Icons.arrow_forward, size: 18, color: cs.primary),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: AppSpacing.sm),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge!
                  .withColor(cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}
