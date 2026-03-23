import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unio_da_sorte/models/print_command.dart';
import 'package:unio_da_sorte/services/bluetooth_printer_service.dart';
import 'package:unio_da_sorte/state/auth_session.dart';
import 'package:unio_da_sorte/theme.dart';

class PrinterTestPage extends StatefulWidget {
  const PrinterTestPage({super.key});

  @override
  State<PrinterTestPage> createState() => _PrinterTestPageState();
}

class _PrinterTestPageState extends State<PrinterTestPage> {
  BluetoothPrinterService? _printer;

  bool _loadingDevices = true;
  String? _error;

  List<dynamic> _bondedDevices =
      const []; // BluetoothDevice, but keep dynamic for web safety
  String? _selectedAddress;

  bool _connecting = false;
  bool _printing = false;

  List<PrintCommand> _lastCommands = const [];

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _printer ??= context.read<AuthSession>().printer;
    // Carregar dispositivos apenas uma vez quando o service estiver disponível.
    if (_loadingDevices) _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() {
      _loadingDevices = true;
      _error = null;
    });

    if (kIsWeb) {
      setState(() {
        _bondedDevices = const [];
        _loadingDevices = false;
        _error = 'Bluetooth não é suportado no web/preview do Dreamflow.';
      });
      return;
    }

    try {
      final printer = _printer;
      if (printer == null) return;
      await printer.ensureEnabled();
      final devices = await printer.getBondedDevices();
      setState(() {
        _bondedDevices = devices;
        _selectedAddress = devices.isNotEmpty
            ? (devices.first as dynamic).address as String?
            : null;
      });
    } catch (e) {
      debugPrint('PrinterTestPage loadDevices failed: $e');
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingDevices = false);
    }
  }

  Future<void> _connectSelected() async {
    final addr = _selectedAddress;
    if (addr == null || addr.trim().isEmpty) {
      setState(() => _error = 'Selecione uma impressora.');
      return;
    }

    String? selectedName;
    for (final d in _bondedDevices) {
      try {
        final a = (d as dynamic).address as String?;
        if (a == addr) {
          selectedName = (d as dynamic).name as String?;
          break;
        }
      } catch (_) {}
    }

    setState(() {
      _connecting = true;
      _error = null;
    });

    try {
      final printer = _printer;
      if (printer == null) return;
      await printer.connect(addr, name: selectedName);
      if (!mounted) return;
      setState(() {});
    } catch (e) {
      debugPrint('PrinterTestPage connect failed: $e');
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _disconnect() async {
    final printer = _printer;
    if (printer == null) return;
    await printer.disconnect();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _printTest() async {
    setState(() {
      _printing = true;
      _error = null;
    });

    try {
      final session = context.read<AuthSession>();
      final commands = await session.fetchPrinterTestCommands();
      _lastCommands = commands;
      final printer = _printer;
      if (printer == null) return;
      await printer.printCommands(commands: commands);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: const Text('Impressão enviada com sucesso.'),
            behavior: SnackBarBehavior.floating,
            width: 420),
      );
    } catch (e) {
      debugPrint('PrinterTestPage printTest failed: $e');
      setState(() =>
          _error = e is BluetoothPrinterException ? e.message : e.toString());
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final printer = _printer;
    final connected = printer?.isConnected == true;

    return Scaffold(
      appBar: AppBar(
        iconTheme: IconThemeData(color: cs.surface),
        title: Text(
          'Teste de Impressão',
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
            onPressed: _loadingDevices ? null : _loadDevices,
            tooltip: 'Atualizar',
            icon: Icon(Icons.refresh, color: cs.surface),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.paddingXl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                color: cs.primaryContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.lg)),
                            child: Icon(Icons.print_outlined,
                                color: cs.onPrimaryContainer),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Impressora Bluetooth',
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Selecione um dispositivo pareado e envie a impressão do endpoint /testarimpressora.',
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
                      if (_error != null) _PrinterInlineError(message: _error!),
                      if (_loadingDevices) const _DevicesLoading(),
                      if (!_loadingDevices) ...[
                        _PrinterDeviceDropdown(
                          devices: _bondedDevices,
                          selectedAddress: _selectedAddress,
                          onChanged: (v) =>
                              setState(() => _selectedAddress = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: FilledButton.tonal(
                                  onPressed: (_connecting || _printing)
                                      ? null
                                      : (connected
                                          ? _disconnect
                                          : _connectSelected),
                                  style: FilledButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppRadius.lg))),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.center,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                            connected
                                                ? Icons.link_off
                                                : Icons.link,
                                            color: cs.primary),
                                        const SizedBox(width: AppSpacing.sm),
                                        Text(
                                            connected
                                                ? 'Desconectar'
                                                : 'Conectar',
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
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: SizedBox(
                                height: 52,
                                child: FilledButton(
                                  onPressed:
                                      (!connected || _connecting || _printing)
                                          ? null
                                          : _printTest,
                                  style: FilledButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppRadius.lg))),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (_printing)
                                        SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: cs.onPrimary),
                                        )
                                      else
                                        Icon(Icons.play_arrow_rounded,
                                            color: cs.onPrimary),
                                      const SizedBox(width: AppSpacing.sm),
                                      Flexible(
                                        child: Text('Imprimir teste',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge!
                                                .withColor(cs.onPrimary)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _ConnectionPill(isConnected: connected),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_lastCommands.isNotEmpty)
                _CommandsPreviewCard(commands: _lastCommands),
            ],
          ),
        ),
      ),
    );
  }
}

class _DevicesLoading extends StatelessWidget {
  const _DevicesLoading();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: AppSpacing.paddingXl,
      decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        children: [
          const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
              child: Text('Carregando dispositivos pareados…',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onSurfaceVariant))),
        ],
      ),
    );
  }
}

class _PrinterDeviceDropdown extends StatelessWidget {
  final List<dynamic> devices;
  final String? selectedAddress;
  final ValueChanged<String?> onChanged;

  const _PrinterDeviceDropdown(
      {required this.devices,
      required this.selectedAddress,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (kIsWeb) {
      return _DisabledField(label: 'Dispositivo', value: 'Indisponível no web');
    }

    if (devices.isEmpty) {
      return _DisabledField(
          label: 'Dispositivo', value: 'Nenhum dispositivo pareado encontrado');
    }

    return InputDecorator(
      decoration: InputDecoration(
        labelText: 'Impressora pareada',
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            borderSide: BorderSide.none),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedAddress,
          isExpanded: true,
          onChanged: onChanged,
          items: [
            for (final d in devices)
              DropdownMenuItem<String>(
                value: (d as dynamic).address as String?,
                child: Text(
                    '${(d as dynamic).name ?? 'Dispositivo'} • ${(d as dynamic).address}',
                    overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
  }
}

class _DisabledField extends StatelessWidget {
  final String label;
  final String value;
  const _DisabledField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.25),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            borderSide: BorderSide.none),
      ),
      child: Text(value,
          style: Theme.of(context)
              .textTheme
              .bodyMedium!
              .withColor(cs.onSurfaceVariant)),
    );
  }
}

class _ConnectionPill extends StatelessWidget {
  final bool isConnected;
  const _ConnectionPill({required this.isConnected});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = isConnected ? cs.tertiaryContainer : cs.surfaceContainerHighest;
    final fg = isConnected ? cs.onTertiaryContainer : cs.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
          color: bg.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isConnected ? Icons.check_circle_outline : Icons.info_outline,
              color: fg, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Text(isConnected ? 'Conectado' : 'Desconectado',
              style: Theme.of(context).textTheme.labelLarge!.withColor(fg)),
        ],
      ),
    );
  }
}

class _CommandsPreviewCard extends StatelessWidget {
  final List<PrintCommand> commands;
  const _CommandsPreviewCard({required this.commands});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: AppSpacing.paddingXl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Prévia (debug)',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Mostra os itens recebidos do backend. A impressão real segue os parâmetros de cada item.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall!
                  .withColor(cs.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: AppSpacing.paddingLg,
              decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadius.lg)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final c in commands) _CommandRow(cmd: c),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommandRow extends StatelessWidget {
  final PrintCommand cmd;
  const _CommandRow({required this.cmd});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    String title;
    String subtitle;
    switch (cmd.type) {
      case PrintCommandType.text:
        title = 'TEXT';
        subtitle = cmd.content;
        break;
      case PrintCommandType.newline:
        title = 'NEWLINE';
        subtitle = '';
        break;
      case PrintCommandType.qrcode:
        title = 'QRCODE';
        subtitle = cmd.content;
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall!
                    .withColor(cs.onPrimaryContainer)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cmd.doubleHeight
                      ? 'align: ${cmd.align.name} • fontScale: ${cmd.fontScale} • doubleHeight'
                      : 'align: ${cmd.align.name} • fontScale: ${cmd.fontScale}',
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium!
                      .withColor(cs.onSurfaceVariant),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrinterInlineError extends StatelessWidget {
  final String message;
  const _PrinterInlineError({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: AppSpacing.paddingLg,
      decoration: BoxDecoration(
          color: cs.errorContainer,
          borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: AppSpacing.md),
          Expanded(
              child: Text(message,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .withColor(cs.onErrorContainer))),
        ],
      ),
    );
  }
}
