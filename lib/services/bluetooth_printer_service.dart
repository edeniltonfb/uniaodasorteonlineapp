import 'dart:typed_data';
import 'dart:convert';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unio_da_sorte/models/print_command.dart';

class BluetoothPrinterException implements Exception {
  final String message;
  const BluetoothPrinterException(this.message);
  @override
  String toString() => 'BluetoothPrinterException($message)';
}

class BluetoothPrinterService {
  static const _storageKeyLastPrinterAddress = 'printer.lastAddress';
  static const _storageKeyLastPrinterName = 'printer.lastName';

  BluetoothConnection? _connection;

  bool get isConnected => _connection?.isConnected == true;

  Future<String?> getLastPrinterAddress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getString(_storageKeyLastPrinterAddress);
      if (v == null || v.trim().isEmpty) return null;
      return v;
    } catch (e) {
      debugPrint('BluetoothPrinterService getLastPrinterAddress failed: $e');
      return null;
    }
  }

  Future<String?> getLastPrinterName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getString(_storageKeyLastPrinterName);
      if (v == null || v.trim().isEmpty) return null;
      return v;
    } catch (e) {
      debugPrint('BluetoothPrinterService getLastPrinterName failed: $e');
      return null;
    }
  }

  Future<void> _persistLastPrinter({required String address, String? name}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKeyLastPrinterAddress, address);
      if (name != null && name.trim().isNotEmpty) {
        await prefs.setString(_storageKeyLastPrinterName, name.trim());
      }
    } catch (e) {
      debugPrint('BluetoothPrinterService persist last printer failed: $e');
    }
  }

  Future<List<BluetoothDevice>> getBondedDevices() async {
    if (kIsWeb) throw const BluetoothPrinterException('Bluetooth não é suportado no web/preview.');
    try {
      return await FlutterBluetoothSerial.instance.getBondedDevices();
    } catch (e) {
      debugPrint('BluetoothPrinterService getBondedDevices failed: $e');
      throw const BluetoothPrinterException('Não foi possível listar dispositivos pareados.');
    }
  }

  Future<void> ensureEnabled() async {
    if (kIsWeb) throw const BluetoothPrinterException('Bluetooth não é suportado no web/preview.');
    try {
      final enabled = await FlutterBluetoothSerial.instance.isEnabled;
      if (enabled == true) return;
      await FlutterBluetoothSerial.instance.requestEnable();
    } catch (e) {
      debugPrint('BluetoothPrinterService ensureEnabled failed: $e');
      throw const BluetoothPrinterException('Ative o Bluetooth para continuar.');
    }
  }

  Future<void> connect(String address, {String? name, bool persistAsLastUsed = true}) async {
    if (kIsWeb) throw const BluetoothPrinterException('Bluetooth não é suportado no web/preview.');
    try {
      await disconnect();
      _connection = await BluetoothConnection.toAddress(address);
      if (persistAsLastUsed) await _persistLastPrinter(address: address, name: name);
    } catch (e) {
      debugPrint('BluetoothPrinterService connect failed: $e');
      throw const BluetoothPrinterException('Não foi possível conectar à impressora.');
    }
  }

  /// Attempts to connect to the last used printer stored locally.
  ///
  /// Returns `true` if it connected; `false` if there's no saved printer.
  /// Throws [BluetoothPrinterException] for connectivity/permission issues.
  Future<bool> tryAutoConnectLastPrinter({bool requestEnable = true}) async {
    if (kIsWeb) return false;
    if (isConnected) return true;
    final address = await getLastPrinterAddress();
    if (address == null) return false;
    if (requestEnable) await ensureEnabled();
    final name = await getLastPrinterName();
    await connect(address, name: name, persistAsLastUsed: true);
    return isConnected;
  }

  Future<void> disconnect() async {
    try {
      await _connection?.close();
    } catch (e) {
      debugPrint('BluetoothPrinterService disconnect failed: $e');
    } finally {
      _connection = null;
    }
  }

  /// Prints a list of [PrintCommand]s.
  ///
  /// Layout behavior:
  /// - A new line is emitted **only** when:
  ///   1) a `NEWLINE` command is received, or
  ///   2) text overflows the current line width (auto-wrap).
  ///
  /// Encoding notes:
  /// - Many ESC/POS printers don't fully support UTF-8. When [useUtf8Encoding]
  ///   is enabled, we send raw UTF-8 bytes for TEXT chunks. If your printer
  ///   renders garbled accents, disable it and rely on the library encoding.
  Future<void> printCommands({required List<PrintCommand> commands, PaperSize paperSize = PaperSize.mm58, bool useUtf8Encoding = true}) async {
    final conn = _connection;
    if (conn == null || conn.isConnected != true) throw const BluetoothPrinterException('Conecte-se a uma impressora primeiro.');

    try {
      final profile = await CapabilityProfile.load();
      final generator = Generator(paperSize, profile);
      final bytes = <int>[];

      var cursorChars = 0; // how many monospace chars already used in current line

      // Start from a known baseline so styles (size/alignment) don’t “leak” between prints.
      bytes.addAll(generator.reset());

      for (final cmd in commands) {
        final built = _buildBytesForCommand(generator, cmd, paperSize: paperSize, cursorChars: cursorChars, useUtf8Encoding: useUtf8Encoding);
        bytes.addAll(built.bytes);
        cursorChars = built.cursorChars;
        // Restore defaults after each command so one line doesn’t affect the next.
        bytes.addAll(_escPosSelectAlignment(PosAlign.left));
        bytes.addAll(_escPosSelectTextScale(widthScale: 1, heightScale: 1));
        bytes.addAll(_escPosSelectBold(false));
        bytes.addAll(_escPosSelectUnderline(false));
        bytes.addAll(_escPosSelectFont(PrintFont.a));
      }

      bytes.addAll(generator.feed(2));
      bytes.addAll(generator.cut());

      conn.output.add(Uint8List.fromList(bytes));
      await conn.output.allSent;
    } catch (e) {
      debugPrint('BluetoothPrinterService printCommands failed: $e');
      throw const BluetoothPrinterException('Falha ao imprimir.');
    }
  }

  _BuiltCommandBytes _buildBytesForCommand(Generator generator, PrintCommand cmd, {required PaperSize paperSize, required int cursorChars, required bool useUtf8Encoding}) {
    final align = switch (cmd.align) {
      PrintAlign.left => PosAlign.left,
      PrintAlign.center => PosAlign.center,
      PrintAlign.right => PosAlign.right,
    };

    final widthScale = cmd.fontScale.clamp(1, 8);
    final heightScale = (cmd.doubleHeight ? 2 : 1).clamp(1, 8);
    switch (cmd.type) {
      case PrintCommandType.text:
        // Some printers ignore the library's size enums; applying ESC/POS scale explicitly is more reliable.
        final b = <int>[
          ..._escPosSelectAlignment(align),
          ..._escPosSelectFont(cmd.font),
          ..._escPosSelectBold(cmd.bold),
          ..._escPosSelectUnderline(cmd.underline),
          ..._escPosSelectTextScale(widthScale: widthScale, heightScale: heightScale),
        ];

        // For line width calculations, only the horizontal (width) scale matters.
        final maxChars = _charsPerLine(paperSize: paperSize, font: cmd.font, scale: widthScale);
        final parts = cmd.content.replaceAll('\r', '').split('\n');
        var cur = cursorChars;

        for (var i = 0; i < parts.length; i++) {
          final part = parts[i];
          final res = _appendWrappedText(generator: generator, bytes: b, text: part, maxCharsPerLine: maxChars, cursorChars: cur, useUtf8Encoding: useUtf8Encoding);
          cur = res;
          if (i != parts.length - 1) {
            b.addAll(_lf());
            cur = 0;
          }
        }

        return _BuiltCommandBytes(bytes: b, cursorChars: cur);
      case PrintCommandType.newline:
        // Many printers are more reliable with raw LF (0x0A) than ESC d n.
        return _BuiltCommandBytes(bytes: _lf(), cursorChars: 0);
      case PrintCommandType.qrcode:
        if (cmd.content.trim().isEmpty) return _BuiltCommandBytes(bytes: generator.feed(1), cursorChars: 0);
        // NOTE: Some printers don't support native ESC/POS QRCode commands and will print
        // the QR payload as text. Raster printing (bitmap) is far more compatible.
        final b = <int>[];
        if (cursorChars > 0) b.addAll(_lf());
        b.addAll(<int>[
          ..._escPosSelectAlignment(align),
           ..._buildQrRasterBytes(generator, data: cmd.content, scale: widthScale, align: align),
          // After raster images, some printers need explicit line feeds to move the head.
          ..._lf(2),
        ]);
        return _BuiltCommandBytes(bytes: b, cursorChars: 0);
    }
  }

  int _appendWrappedText({required Generator generator, required List<int> bytes, required String text, required int maxCharsPerLine, required int cursorChars, required bool useUtf8Encoding}) {
    var remaining = text;
    var cur = cursorChars;

    while (remaining.isNotEmpty) {
      final available = maxCharsPerLine - cur;
      if (available <= 0) {
        bytes.addAll(_lf());
        cur = 0;
        continue;
      }

      if (remaining.length <= available) {
        bytes.addAll(_encodeTextChunk(remaining, useUtf8Encoding: useUtf8Encoding));
        cur += remaining.length;
        break;
      }

      final slice = remaining.substring(0, available);
      var breakAt = slice.lastIndexOf(' ');
      if (breakAt <= 0) breakAt = available; // hard split when no spaces fit

      final chunk = remaining.substring(0, breakAt);
      bytes.addAll(_encodeTextChunk(chunk, useUtf8Encoding: useUtf8Encoding));
      bytes.addAll(_lf());
      cur = 0;

      remaining = remaining.substring(breakAt);
      if (remaining.startsWith(' ')) remaining = remaining.replaceFirst(RegExp(r'^ +'), '');
    }

    return cur;
  }

  /// Raw LF is the most compatible "new line" across ESC/POS printers.
  /// Some devices ignore or partially support `ESC d n` feeds.
  List<int> _lf([int lines = 1]) {
    final n = lines.clamp(1, 255);
    return List<int>.filled(n, 0x0A);
  }

  List<int> _encodeTextChunk(String text, {required bool useUtf8Encoding}) {
    if (useUtf8Encoding) return utf8.encode(text);
    try {
      return latin1.encode(text);
    } catch (_) {
      // Replace any non-latin1 code points with '?'
      final sanitized = String.fromCharCodes(text.runes.map((r) => r <= 0xFF ? r : 0x3F));
      return latin1.encode(sanitized);
    }
  }

  int _charsPerLine({required PaperSize paperSize, required PrintFont font, required int scale}) {
    // Typical ESC/POS monospace character counts.
    final base = switch (paperSize) {
      PaperSize.mm80 => font == PrintFont.b ? 64 : 48,
      _ => font == PrintFont.b ? 42 : 32,
    };
    final s = scale.clamp(1, 8);
    final effective = base ~/ s;
    return effective.clamp(1, base);
  }

  List<int> _buildQrRasterBytes(Generator generator, {required String data, required int scale, required PosAlign align}) {
    try {
      // Map fontScale (1..8) to a reasonable QR module pixel size.
      final modulePx = switch (scale.clamp(1, 8)) {
        1 => 3,
        2 => 4,
        3 => 5,
        4 => 6,
        5 => 7,
        6 => 8,
        7 => 9,
        _ => 10,
      };
      const quietZoneModules = 4;

      final qr = QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M);
      final qrImage = QrImage(qr);
      final m = qr.moduleCount;
      final size = (m + quietZoneModules * 2) * modulePx;
      final image = img.Image(width: size, height: size);
      img.fill(image, color: img.ColorRgb8(255, 255, 255));

      for (var y = 0; y < m; y++) {
        for (var x = 0; x < m; x++) {
          final isDark = qrImage.isDark(x, y);
          if (!isDark) continue;
          final left = (x + quietZoneModules) * modulePx;
          final top = (y + quietZoneModules) * modulePx;
          img.fillRect(image, x1: left, y1: top, x2: left + modulePx - 1, y2: top + modulePx - 1, color: img.ColorRgb8(0, 0, 0));
        }
      }

      // imageRaster is supported by most ESC/POS devices.
      return generator.imageRaster(image, align: align);
    } catch (e) {
      debugPrint('BluetoothPrinterService _buildQrRasterBytes failed: $e');
      // Fallback: attempt native QR command as a last resort.
      final qrSize = switch (scale.clamp(1, 8)) {
        1 || 2 => QRSize.size3,
        3 || 4 => QRSize.size4,
        5 || 6 => QRSize.size6,
        _ => QRSize.size8,
      };
      return generator.qrcode(data, align: align, size: qrSize);
    }
  }

  /// ESC a n
  /// n=0 left, 1 center, 2 right
  List<int> _escPosSelectAlignment(PosAlign align) {
    final n = switch (align) {
      PosAlign.left => 0,
      PosAlign.center => 1,
      PosAlign.right => 2,
    };
    return <int>[0x1B, 0x61, n];
  }

  /// GS ! n  (text size)
  ///
  /// ESC/POS encoding (most common):
  /// - low nibble  = height multiplier-1
  /// - high nibble = width multiplier-1
  /// Valid multipliers are 1..8.
  List<int> _escPosSelectTextScale({required int widthScale, required int heightScale}) {
    final w = widthScale.clamp(1, 8);
    final h = heightScale.clamp(1, 8);
    final n = (((w - 1) & 0x0F) << 4) | ((h - 1) & 0x0F);
    return <int>[0x1D, 0x21, n];
  }

  /// ESC E n (bold)
  List<int> _escPosSelectBold(bool enabled) => <int>[0x1B, 0x45, enabled ? 1 : 0];

  /// ESC - n (underline)
  /// n=0 off, 1 on (1-dot)
  List<int> _escPosSelectUnderline(bool enabled) => <int>[0x1B, 0x2D, enabled ? 1 : 0];

  /// ESC M n (font)
  /// n=0 font A, 1 font B
  List<int> _escPosSelectFont(PrintFont font) => <int>[0x1B, 0x4D, font == PrintFont.b ? 1 : 0];
}

class _BuiltCommandBytes {
  final List<int> bytes;
  final int cursorChars;
  const _BuiltCommandBytes({required this.bytes, required this.cursorChars});
}
