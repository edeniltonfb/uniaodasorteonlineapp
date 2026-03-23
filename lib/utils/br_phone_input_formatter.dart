import 'package:flutter/services.dart';

/// Formata números no padrão brasileiro:
/// - 11 dígitos: (##) #####-####
/// - 10 dígitos: (##) ####-####
///
/// Mantém somente dígitos no valor subjacente.
class BrPhoneInputFormatter extends TextInputFormatter {
  static String digitsOnly(String input) => input.replaceAll(RegExp(r'\D'), '');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = digitsOnly(newValue.text);
    final clamped = digits.length > 11 ? digits.substring(0, 11) : digits;

    final formatted = _format(clamped);
    final selectionIndex = _selectionIndexForDigits(formatted, clamped.length);

    return TextEditingValue(text: formatted, selection: TextSelection.collapsed(offset: selectionIndex));
  }

  String _format(String digits) {
    if (digits.isEmpty) return '';

    final d = digits;
    final buf = StringBuffer();

    // (AA)
    if (d.length <= 2) {
      buf.write('(');
      buf.write(d);
      return buf.toString();
    }

    buf.write('(');
    buf.write(d.substring(0, 2));
    buf.write(') ');

    final rest = d.substring(2);
    final isMobile = d.length >= 11; // 11 dígitos tende a ser celular

    if (isMobile) {
      // #####-####
      if (rest.length <= 5) {
        buf.write(rest);
        return buf.toString();
      }
      buf.write(rest.substring(0, 5));
      buf.write('-');
      buf.write(rest.substring(5, rest.length.clamp(5, 9)));
      return buf.toString();
    }

    // ####-####
    if (rest.length <= 4) {
      buf.write(rest);
      return buf.toString();
    }
    buf.write(rest.substring(0, 4));
    buf.write('-');
    buf.write(rest.substring(4, rest.length.clamp(4, 8)));
    return buf.toString();
  }

  int _selectionIndexForDigits(String formatted, int digitsCount) {
    if (digitsCount <= 0) return 0;

    var seenDigits = 0;
    for (var i = 0; i < formatted.length; i++) {
      if (_isDigit(formatted.codeUnitAt(i))) {
        seenDigits++;
        if (seenDigits >= digitsCount) return i + 1;
      }
    }
    return formatted.length;
  }

  bool _isDigit(int codeUnit) => codeUnit >= 48 && codeUnit <= 57;
}
