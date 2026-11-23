/// Tiện ích xử lý chữ tiếng Việt cho việc so khớp (không dùng để hiển thị).
library;

const _withMarks = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _withoutMarks = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

final Map<int, int> _markMap = {
  for (var i = 0; i < _withMarks.length; i++)
    _withMarks.codeUnitAt(i): _withoutMarks.codeUnitAt(i),
};

/// Bỏ dấu + chữ thường: "Cà Phê Sữa" → "ca phe sua".
///
/// Người dùng gõ nhanh hay bỏ dấu ("cafe", "an trua"), so khớp trên dạng
/// không dấu thì "ăn trưa" và "an trua" là một.
String foldVietnamese(String input) {
  final lower = input.toLowerCase();
  final out = StringBuffer();
  for (final unit in lower.codeUnits) {
    out.writeCharCode(_markMap[unit] ?? unit);
  }
  return out.toString();
}

/// Bỏ dấu + gộp khoảng trắng thừa.
String normalizeForMatch(String input) =>
    foldVietnamese(input).replaceAll(RegExp(r'\s+'), ' ').trim();
