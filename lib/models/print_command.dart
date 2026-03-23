import 'package:flutter/foundation.dart';

enum PrintCommandType { text, newline, qrcode }

enum PrintAlign { left, center, right }

enum PrintFont { a, b }

@immutable
class PrintCommand {
  final PrintCommandType type;
  final PrintAlign align;
  /// Width multiplier (1..8) applied via ESC/POS `GS ! n`.
  ///
  /// Example: `fontScale=1` keeps normal width; `fontScale=2` is double width.
  final int fontScale;

  /// If true, applies “Double Height” (heightScale=2) while keeping width based
  /// on [fontScale].
  final bool doubleHeight;
  final bool bold;
  final bool underline;
  final PrintFont font;
  final String content;

  const PrintCommand({required this.type, required this.align, required this.fontScale, required this.doubleHeight, required this.bold, required this.underline, required this.font, required this.content});

  static PrintCommandType _parseType(Object? raw) {
    final v = (raw ?? '').toString().trim().toUpperCase();
    switch (v) {
      case 'TEXT':
        return PrintCommandType.text;
      case 'NEWLINE':
      case 'LINE_BREAK':
      case 'BR':
        return PrintCommandType.newline;
      case 'QRCODE':
      case 'QR_CODE':
      case 'QR-CODE':
      case 'QR':
        return PrintCommandType.qrcode;
      default:
        if (v.isNotEmpty) {
          debugPrint('PrintCommand: unknown type="$v". Falling back to TEXT.');
        }
        return PrintCommandType.text;
    }
  }

  static PrintAlign _parseAlign(Object? raw) {
    final v = (raw ?? '').toString().trim().toLowerCase();
    switch (v) {
      case 'left':
      case 'esquerda':
        return PrintAlign.left;
      case 'right':
      case 'direita':
        return PrintAlign.right;
      case 'center':
      case 'centro':
      default:
        return PrintAlign.center;
    }
  }

  static bool _parseBool(Object? raw, {required bool defaultValue}) {
    if (raw == null) return defaultValue;
    if (raw is bool) return raw;
    final v = raw.toString().trim().toLowerCase();
    if (v == '1' || v == 'true' || v == 't' || v == 'yes' || v == 'y' || v == 'sim' || v == 's') return true;
    if (v == '0' || v == 'false' || v == 'f' || v == 'no' || v == 'n' || v == 'nao' || v == 'não') return false;
    return defaultValue;
  }

  static PrintFont _parseFont(Object? raw) {
    final v = (raw ?? '').toString().trim().toUpperCase();
    switch (v) {
      case 'B':
      case '1':
        return PrintFont.b;
      case 'A':
      case '0':
      default:
        return PrintFont.a;
    }
  }

  static Object? _pick(Map<String, dynamic> json, List<String> keys) {
    for (final k in keys) {
      if (json.containsKey(k) && json[k] != null) return json[k];
    }
    return null;
  }

  static int _parseScale(Object? raw, {int fallback = 1}) {
    final v = raw ?? fallback;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }

  factory PrintCommand.fromJson(Map<String, dynamic> json) {
    final rawType = _pick(json, const ['type', 'tipo', 'command', 'comando', 'cmd', 'printType']);
    final rawAlign = _pick(json, const ['align', 'alinhamento', 'alignment']);

    // Back-compat: some backends used `font` as the numeric scale.
    // Now `font` can also be "A"/"B". We disambiguate by checking if it's numeric.
    final rawScalePrimary = _pick(json, const ['fontScale', 'scale', 'tamanho', 'size']);
    final rawFontMaybe = _pick(json, const ['font', 'fonte']);
    final rawScaleFromFont = (rawFontMaybe is num) ? rawFontMaybe : int.tryParse((rawFontMaybe ?? '').toString());
    final rawScale = rawScalePrimary ?? rawScaleFromFont;

    // Legacy fields (supported for back-compat).
    final rawWidthScale = _pick(json, const ['widthScale', 'scaleWidth', 'fontWidth', 'largura', 'larguraFonte', 'wScale', 'w']);
    final rawHeightScale = _pick(json, const ['heightScale', 'scaleHeight', 'fontHeight', 'altura', 'alturaFonte', 'hScale', 'h']);
    final rawDoubleHeight = _pick(json, const ['doubleHeight', 'double_height', 'alturaDupla', 'altura_dupla']);

    final rawBold = _pick(json, const ['bold', 'negrito']);
    final rawUnderline = _pick(json, const ['underline', 'sublinhado']);

    // Prefer explicit `font` if it's A/B; otherwise default to A.
    final font = (rawFontMaybe is String && (rawFontMaybe.trim().toUpperCase() == 'A' || rawFontMaybe.trim().toUpperCase() == 'B')) ? _parseFont(rawFontMaybe) : PrintFont.a;

    final rawContent = _pick(json, const ['content', 'texto', 'text', 'value', 'valor', 'data']);

    // New contract:
    // - fontScale controls WIDTH only.
    // - doubleHeight controls HEIGHT (2x) only.
    // Back-compat:
    // - if legacy `widthScale` exists, treat it as fontScale.
    // - if legacy `heightScale` exists, treat >1 as doubleHeight.
    final explicitFontScale = rawScalePrimary != null;
    final resolvedFontScale = (explicitFontScale
            ? _parseScale(rawScale, fallback: 1)
            : (rawWidthScale != null ? _parseScale(rawWidthScale, fallback: 1) : _parseScale(rawScale, fallback: 1)))
        .clamp(1, 8);

    final resolvedDoubleHeight = rawDoubleHeight != null
        ? _parseBool(rawDoubleHeight, defaultValue: false)
        : (rawHeightScale != null ? _parseScale(rawHeightScale, fallback: 1) >= 2 : false);

    return PrintCommand(
      type: _parseType(rawType),
      align: _parseAlign(rawAlign),
      fontScale: resolvedFontScale,
      doubleHeight: resolvedDoubleHeight,
      bold: _parseBool(rawBold, defaultValue: false),
      underline: _parseBool(rawUnderline, defaultValue: false),
      font: font,
      content: (rawContent ?? '').toString(),
    );
  }

  PrintCommand copyWith({PrintCommandType? type, PrintAlign? align, int? fontScale, bool? doubleHeight, bool? bold, bool? underline, PrintFont? font, String? content}) {
    return PrintCommand(
      type: type ?? this.type,
      align: align ?? this.align,
      fontScale: fontScale ?? this.fontScale,
      doubleHeight: doubleHeight ?? this.doubleHeight,
      bold: bold ?? this.bold,
      underline: underline ?? this.underline,
      font: font ?? this.font,
      content: content ?? this.content,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': describeEnum(type),
        'align': describeEnum(align),
        'fontScale': fontScale,
        'doubleHeight': doubleHeight,
        'bold': bold,
        'underline': underline,
        'font': font == PrintFont.b ? 'B' : 'A',
        'content': content,
      };
}
