import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/services/api_client.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _busy = false;
  String? _error;
  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;

  late final AnimationController _anim;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 420));
    _fade = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    _slide = Tween(begin: const Offset(0, 0.05), end: Offset.zero)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String? _validateCurrent(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Informe a senha atual.';
    if (value.length < 3) return 'Senha atual inválida.';
    return null;
  }

  String? _validateNew(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Informe a nova senha.';
    if (value.length < 3) return 'Nova senha inválida.';
    if (value == _currentCtrl.text.trim())
      return 'A nova senha deve ser diferente da atual.';
    return null;
  }

  String? _validateConfirm(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Confirme a nova senha.';
    if (value != _newCtrl.text.trim()) return 'As senhas não conferem.';
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);

    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      await context.read<AuthSession>().changePassword(
            senhaAtual: _currentCtrl.text.trim(),
            senhaNova: _newCtrl.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Senha alterada com sucesso.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : e.toString();
      setState(() => _error = msg);
      debugPrint('ChangePasswordPage submit failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Alterar senha',
          style: TextStyle(color: cs.surface),
        ),
        backgroundColor: cs.primary,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.paddingXl,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: FadeTransition(
                opacity: _fade,
                child: SlideTransition(
                  position: _slide,
                  child: Card(
                    child: Padding(
                      padding: AppSpacing.paddingXl,
                      child: Form(
                        key: _formKey,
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
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md),
                                  ),
                                  child: Icon(Icons.key_outlined,
                                      color: cs.onPrimaryContainer),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('Segurança',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text('Defina uma nova senha numérica',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium!
                                              .withColor(cs.onSurfaceVariant)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            TextFormField(
                              controller: _currentCtrl,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.password],
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              obscureText: !_showCurrent,
                              decoration: InputDecoration(
                                labelText: 'Senha atual',
                                hintText: 'Somente números',
                                prefixIcon:
                                    Icon(Icons.lock_outline, color: cs.primary),
                                suffixIcon: IconButton(
                                  tooltip: _showCurrent ? 'Ocultar' : 'Mostrar',
                                  onPressed: () => setState(
                                      () => _showCurrent = !_showCurrent),
                                  icon: Icon(
                                      _showCurrent
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: cs.onSurfaceVariant),
                                ),
                              ),
                              validator: _validateCurrent,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _newCtrl,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              obscureText: !_showNew,
                              decoration: InputDecoration(
                                labelText: 'Nova senha',
                                hintText: 'Somente números',
                                prefixIcon: Icon(Icons.password_outlined,
                                    color: cs.primary),
                                suffixIcon: IconButton(
                                  tooltip: _showNew ? 'Ocultar' : 'Mostrar',
                                  onPressed: () =>
                                      setState(() => _showNew = !_showNew),
                                  icon: Icon(
                                      _showNew
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: cs.onSurfaceVariant),
                                ),
                              ),
                              validator: _validateNew,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _confirmCtrl,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              obscureText: !_showConfirm,
                              onFieldSubmitted: (_) => _busy ? null : _submit(),
                              decoration: InputDecoration(
                                labelText: 'Confirmar nova senha',
                                hintText: 'Repita a nova senha',
                                prefixIcon: Icon(Icons.verified_outlined,
                                    color: cs.primary),
                                suffixIcon: IconButton(
                                  tooltip: _showConfirm ? 'Ocultar' : 'Mostrar',
                                  onPressed: () => setState(
                                      () => _showConfirm = !_showConfirm),
                                  icon: Icon(
                                      _showConfirm
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      color: cs.onSurfaceVariant),
                                ),
                              ),
                              validator: _validateConfirm,
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              _InlineError(message: _error!),
                            ],
                            const SizedBox(height: AppSpacing.xl),
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed: _busy ? null : _submit,
                                style: FilledButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                            AppRadius.lg))),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: _busy
                                      ? SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: cs.onPrimary))
                                      : Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.check_circle_outline,
                                                color: cs.onPrimary),
                                            const SizedBox(
                                                width: AppSpacing.sm),
                                            Text('Salvar',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelLarge!
                                                    .withColor(cs.onPrimary)),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              'Dica: use uma senha numérica forte e evite sequências fáceis.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall!
                                  .withColor(cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  final String message;
  const _InlineError({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall!
                  .withColor(cs.onErrorContainer),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}
