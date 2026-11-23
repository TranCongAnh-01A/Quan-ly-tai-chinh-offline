import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class CurrencyInputFormatter extends TextInputFormatter {
  final NumberFormat _formatter = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '',
    decimalDigits: 0,
  );

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    // Remove any non-digit characters
    String cleanText = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    
    if (cleanText.isEmpty) {
      return newValue.copyWith(text: '');
    }

    try {
      final number = int.parse(cleanText);
      final newText = _formatter.format(number).trim();

      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
    } catch (e) {
      // Return old value if parsing fails
      return oldValue;
    }
  }
}

/// Đọc số tiền từ ô nhập đã định dạng ("1.250.000" → 1250000).
/// Trả về null nếu ô trống hoặc không có chữ số.
double? parseVndInput(String text) {
  final digits = text.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.isEmpty) return null;
  return double.tryParse(digits);
}

/// Định dạng số tiền để điền sẵn vào ô nhập dùng [CurrencyInputFormatter].
String formatVndInput(double amount) {
  if (amount == 0) return '';
  return CurrencyInputFormatter()
      .formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(text: amount.abs().round().toString()),
      )
      .text;
}
