import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';
import 'package:unio_da_sorte/utils/br_phone_input_formatter.dart';

class WhatsappValidationPage extends StatefulWidget {
  const WhatsappValidationPage({super.key});

  @override
  State<WhatsappValidationPage> createState() => _WhatsappValidationPageState();
}

class _WhatsappValidationPageState extends State<WhatsappValidationPage>
    with SingleTickerProviderStateMixin {
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  final _phoneFormatter = BrPhoneInputFormatter();

  bool _busySend = false;
  bool _busyValidate = false;
  String? _error;
  String? _info;

  late final AnimationController _anim;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 420));
    _fade = CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic);
    _slide = Tween(begin: const Offset(0, 0.04), end: Offset.zero)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  String get _phoneDigits => BrPhoneInputFormatter.digitsOnly(_phoneCtrl.text);

  bool _validatePhone() {
    final d = _phoneDigits;
    if (d.length != 10 && d.length != 11) {
      setState(() {
        _error = 'Informe um WhatsApp válido com DDD (10 ou 11 dígitos).';
        _info = null;
      });
      return false;
    }
    return true;
  }

  Future<void> _sendCode() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _info = null;
    });

    if (!_validatePhone()) return;

    setState(() => _busySend = true);
    try {
      await context
          .read<AuthSession>()
          .solicitarCodigoWhatsapp(whatsappDigits: _phoneDigits);
      if (!mounted) return;
      setState(() {
        _info =
            'Código enviado. Confira seu WhatsApp e digite os 6 dígitos abaixo.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('ApiException: ', ''));
    } finally {
      if (mounted) setState(() => _busySend = false);
    }
  }

  Future<void> _validate() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _info = null;
    });

    if (!_validatePhone()) return;

    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Informe o código de 6 dígitos.');
      return;
    }

    setState(() => _busyValidate = true);
    try {
      await context.read<AuthSession>().validarWhatsapp(codigo: code);
      if (!mounted) return;
      context.go('/');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('ApiException: ', ''));
    } finally {
      if (mounted) setState(() => _busyValidate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Validar Whatsapp',
          style: TextStyle(color: cs.surface),
        ),
        backgroundColor: cs.primary,
        automaticallyImplyLeading: false,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: cs.tertiaryContainer,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                child: Icon(Icons.verified_user_outlined,
                                    color: cs.onTertiaryContainer),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Acesso pendente',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      'Para liberar Servas e Vendas, valide seu WhatsApp. Você vai receber um código de 6 dígitos no número informado.',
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
                          TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(11),
                              _phoneFormatter
                            ],
                            decoration: InputDecoration(
                              labelText: 'WhatsApp',
                              hintText: '(11) 91234-5678',
                              prefixIcon:
                                  Icon(Icons.phone_iphone, color: cs.primary),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          SizedBox(
                            height: 48,
                            child: FilledButton.tonal(
                              onPressed:
                                  _busySend || _busyValidate ? null : _sendCode,
                              style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.lg))),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: _busySend
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: cs.primary))
                                    : FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.center,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.sms_outlined,
                                                color: cs.primary),
                                            const SizedBox(
                                                width: AppSpacing.sm),
                                            Text('Enviar código',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelLarge!
                                                    .withColor(cs.primary)),
                                          ],
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          TextFormField(
                            controller: _codeCtrl,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6)
                            ],
                            onFieldSubmitted: (_) =>
                                (_busyValidate || _busySend)
                                    ? null
                                    : _validate(),
                            decoration: InputDecoration(
                              labelText: 'Código (6 dígitos)',
                              hintText: '000000',
                              prefixIcon: Icon(Icons.lock_clock_outlined,
                                  color: cs.primary),
                            ),
                          ),
                          if (_info != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            _InlineInfo(message: _info!),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            _InlineError(message: _error!),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed:
                                  _busyValidate || _busySend ? null : _validate,
                              style: FilledButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.lg))),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: _busyValidate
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
                                          Icon(Icons.verified_outlined,
                                              color: cs.onPrimary),
                                          const SizedBox(width: AppSpacing.sm),
                                          Text('Validar e continuar',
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
                          SizedBox(
                            height: 48,
                            child: TextButton(
                              onPressed: () => context.read<AuthSession>().logout(
                                  reason:
                                      'user requested logout (not validated)'),
                              style: TextButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.lg))),
                              child: Text('Sair',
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
          borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
              child: Text(message,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall!
                      .withColor(cs.onErrorContainer),
                  softWrap: true)),
        ],
      ),
    );
  }
}

class _InlineInfo extends StatelessWidget {
  final String message;
  const _InlineInfo({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
          color: cs.secondaryContainer,
          borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: cs.onSecondaryContainer),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
              child: Text(message,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall!
                      .withColor(cs.onSecondaryContainer),
                  softWrap: true)),
        ],
      ),
    );
  }
}
