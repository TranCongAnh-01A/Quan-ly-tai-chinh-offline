import '../constants/categories.dart';
import '../constants/wallets.dart';
import 'vietnamese_text.dart';

/// Kết quả phân tích 1 câu nhập nhanh.
class QuickEntry {
  final double? amount;
  final bool isIncome;

  /// Null nếu không đoán được — UI để người dùng tự chọn.
  final String? categoryId;
  final String? walletKey;
  final DateTime date;

  /// Phần chữ còn lại sau khi bỏ số tiền/ngày/ví — dùng làm ghi chú.
  final String note;

  const QuickEntry({
    required this.amount,
    required this.isIncome,
    required this.categoryId,
    required this.walletKey,
    required this.date,
    required this.note,
  });

  bool get isComplete => amount != null && amount! > 0;
}

/// Phân tích câu kiểu "cafe 35k hôm qua", "lương 15tr ck", "grab 52.000".
///
/// Chạy hoàn toàn offline bằng luật đơn giản. Thứ tự ưu tiên khi đoán danh
/// mục: (1) ghi chú từng dùng trước đây → danh mục khi đó, (2) tên danh mục
/// xuất hiện trong câu, (3) từ khóa có sẵn.
class QuickEntryParser {
  QuickEntryParser._();

  // Số + đơn vị: 35k, 35 k, 1tr5, 1.5tr, 2 triệu, 500 nghìn, 35.000, 35,000đ
  static final RegExp _amountPattern = RegExp(
    r'(?<![\w/])(\d+(?:[.,]\d+)*)\s*(k|nghin|ngan|n|tr|trieu|cu|m|d|vnd)?(\d{1,3})?(?![\w/])',
  );

  static final RegExp _datePattern =
      RegExp(r'(?<![\w/])(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?(?![\w/])');

  /// Từ khóa → danh mục mặc định (đã bỏ dấu). Cụm dài đặt trước để khớp trước.
  static const Map<String, List<String>> _keywords = {
    'food': [
      'an sang', 'an trua', 'an toi', 'an vat', 'tra sua', 'ca phe', 'cafe',
      'cf', 'com', 'pho', 'bun', 'banh', 'mi', 'lau', 'nuong', 'tra da',
      'nuoc ngot', 'sinh to', 'kem', 'an', 'uong', 'nhau', 'bia', 'di cho',
      'sieu thi', 'grabfood', 'shopeefood', 'baemin',
    ],
    'transport': [
      'grab', 'be bike', 'be car', 'gojek', 'xanh sm', 'taxi', 'xang', 'do xang', 'gui xe',
      've xe', 'xe buyt', 'bus', 'xe om', 'sua xe', 'rua xe', 'cau duong',
      'may bay', 'tau',
    ],
    'shopping': [
      'shopee', 'lazada', 'tiki', 'tiktok shop', 'quan ao', 'ao thun',
      'giay', 'my pham', 'mua',
    ],
    'entertainment': [
      'xem phim', 'phim', 'netflix', 'spotify', 'youtube', 'game', 'karaoke',
      'du lich', 'choi',
    ],
    'bills': [
      'tien nha', 'thue nha', 'tien dien', 'tien nuoc', 'dien nuoc',
      'internet', 'wifi', 'tien mang', 'dien thoai', 'nap the', 'cuoc', 'hoa don',
      'phi',
    ],
    'health': [
      'thuoc', 'kham', 'benh vien', 'nha khoa', 'gym', 'bao hiem',
    ],
    'education': [
      'hoc phi', 'khoa hoc', 'sach', 'hoc',
    ],
  };

  /// Từ khóa thu nhập (đã bỏ dấu). Tránh từ đơn trùng nghĩa khi bỏ dấu:
  /// "ban" (bán/bàn), "nhan" (nhận/nhẫn), "lai" (lãi/lại), "thuong"
  /// (thưởng/thương) — chỉ dùng dạng cụm.
  static const List<String> _incomeWords = [
    'luong', 'tien thuong', 'thuong tet', 'bonus', 'duoc cho', 'duoc tang',
    'nhan tien', 'nhan luong', 'thu nhap', 'ban hang', 'ban do', 'tien lai',
    'hoan tien', 'freelance',
  ];

  /// Cụm chỉ ví ngân hàng chung chung.
  static const List<String> _bankWords = ['chuyen khoan', 'ck', 'quet the', 'atm'];
  static const List<String> _cashWords = ['tien mat', 'tm'];

  static QuickEntry parse(
    String input, {
    DateTime? now,
    List<ExpenseCategory>? categories,
    List<WalletInfo>? wallets,
    Map<String, String> learnedCategories = const {},
  }) {
    final today = now ?? DateTime.now();
    final cats = categories ?? CategoryRegistry.all;
    final ws = wallets ?? WalletRegistry.active;

    // Làm việc trên bản bỏ dấu, nhưng giữ bản gốc để trích ghi chú có dấu.
    // foldVietnamese giữ nguyên độ dài chuỗi nên chỉ số 2 bản khớp nhau.
    final original = input.trim();
    final folded = foldVietnamese(original);
    final removed = List<bool>.filled(original.length, false);

    void markRemoved(int start, int end) {
      for (var i = start; i < end && i < removed.length; i++) {
        removed[i] = true;
      }
    }

    // ── Ngày ──
    var date = DateTime(today.year, today.month, today.day);
    final relative = <String, int>{
      'hom kia': -2,
      'hom qua': -1,
      'hqua': -1,
      'hom nay': 0,
    };
    for (final entry in relative.entries) {
      final idx = _findWord(folded, entry.key);
      if (idx >= 0) {
        date = date.add(Duration(days: entry.value));
        markRemoved(idx, idx + entry.key.length);
        break;
      }
    }
    final dateMatch = _datePattern.firstMatch(folded);
    if (dateMatch != null) {
      final d = int.parse(dateMatch.group(1)!);
      final m = int.parse(dateMatch.group(2)!);
      var y = today.year;
      final yRaw = dateMatch.group(3);
      if (yRaw != null) {
        y = int.parse(yRaw);
        if (y < 100) y += 2000;
      }
      if (m >= 1 && m <= 12 && d >= 1 && d <= DateTime(y, m + 1, 0).day) {
        date = DateTime(y, m, d);
        markRemoved(dateMatch.start, dateMatch.end);
      }
    }

    // ── Số tiền: lấy số có đơn vị trước, không có thì số đầu tiên ──
    double? amount;
    RegExpMatch? amountMatch;
    for (final m in _amountPattern.allMatches(folded)) {
      if (removed[m.start]) continue;
      if (m.group(2) != null || amountMatch == null) {
        amountMatch = m;
        if (m.group(2) != null) break;
      }
    }
    if (amountMatch != null) {
      amount = _toAmount(
        amountMatch.group(1)!,
        amountMatch.group(2),
        amountMatch.group(3),
      );
      markRemoved(amountMatch.start, amountMatch.end);
    }

    // ── Thu hay chi ──
    var isIncome = original.startsWith('+');
    if (!isIncome) {
      isIncome = _incomeWords.any((w) => _findWord(folded, w) >= 0);
    }

    // ── Ví ──
    String? walletKey;
    // Tên ví người dùng đặt (dài trước, để "Techcombank" thắng "bank")
    final byName = [...ws]..sort((a, b) => b.name.length.compareTo(a.name.length));
    for (final w in byName) {
      final key = normalizeForMatch(w.name);
      if (key.isEmpty) continue;
      final idx = _findWord(folded, key);
      if (idx >= 0) {
        walletKey = w.key;
        markRemoved(idx, idx + key.length);
        break;
      }
    }
    if (walletKey == null) {
      for (final (words, key) in [
        (_cashWords, 'cash'),
        (_bankWords, 'bank'),
      ]) {
        for (final word in words) {
          final idx = _findWord(folded, word);
          if (idx >= 0 && ws.any((w) => w.key == key)) {
            walletKey = key;
            markRemoved(idx, idx + word.length);
            break;
          }
        }
        if (walletKey != null) break;
      }
    }

    // ── Ghi chú: phần còn lại ──
    final noteBuf = StringBuffer();
    for (var i = 0; i < original.length; i++) {
      if (!removed[i]) noteBuf.write(original[i]);
    }
    var note = noteBuf
        .toString()
        .replaceAll(RegExp(r'^\s*\+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (note.isNotEmpty) {
      note = note[0].toUpperCase() + note.substring(1);
    }

    // ── Danh mục ──
    final typeCats = cats.where((c) => c.isIncome == isIncome).toList();
    String? categoryId;

    final learned = learnedCategories[normalizeForMatch(note)];
    if (learned != null && typeCats.any((c) => c.id == learned)) {
      categoryId = learned;
    }

    if (categoryId == null) {
      final byLen = [...typeCats]
        ..sort((a, b) => b.name.length.compareTo(a.name.length));
      for (final c in byLen) {
        if (c.isHidden) continue;
        final key = normalizeForMatch(c.name);
        if (key.length >= 2 && _findWord(folded, key) >= 0) {
          categoryId = c.id;
          break;
        }
      }
    }

    if (categoryId == null && !isIncome) {
      var bestLen = 0;
      for (final entry in _keywords.entries) {
        if (!typeCats.any((c) => c.id == entry.key && !c.isHidden)) continue;
        for (final word in entry.value) {
          if (word.length > bestLen && _findWord(folded, word) >= 0) {
            bestLen = word.length;
            categoryId = entry.key;
          }
        }
      }
    }

    if (categoryId == null && isIncome &&
        typeCats.any((c) => c.id == defaultIncomeCategoryId)) {
      categoryId = defaultIncomeCategoryId;
    }

    return QuickEntry(
      amount: amount,
      isIncome: isIncome,
      categoryId: categoryId,
      walletKey: walletKey,
      date: date,
      note: note,
    );
  }

  /// Tìm [word] như 1 từ trọn vẹn trong [text] (cả 2 đã bỏ dấu). -1 nếu không.
  static int _findWord(String text, String word) {
    var from = 0;
    while (true) {
      final idx = text.indexOf(word, from);
      if (idx < 0) return -1;
      final before = idx == 0 ? ' ' : text[idx - 1];
      final afterIdx = idx + word.length;
      final after = afterIdx >= text.length ? ' ' : text[afterIdx];
      if (!_isWordChar(before) && !_isWordChar(after)) return idx;
      from = idx + 1;
    }
  }

  static bool _isWordChar(String ch) => RegExp(r'[a-z0-9]').hasMatch(ch);

  static double? _toAmount(String number, String? unit, String? tail) {
    final u = unit ?? '';
    double base;
    final hasSep = number.contains('.') || number.contains(',');

    if (hasSep && (u == 'k' || u == 'tr' || u == 'trieu' || u == 'm' ||
        u == 'cu' || u == 'nghin' || u == 'ngan' || u == 'n')) {
      // "1.5tr", "2,5k" → số thập phân
      base = double.tryParse(number.replaceAll(',', '.')) ?? 0;
    } else {
      // "35.000", "1,200,000" → dấu phân cách hàng nghìn
      base = double.tryParse(number.replaceAll(RegExp(r'[.,]'), '')) ?? 0;
    }

    double multiplier;
    switch (u) {
      case 'k':
      case 'nghin':
      case 'ngan':
      case 'n':
        multiplier = 1000;
      case 'tr':
      case 'trieu':
      case 'cu':
      case 'm':
        multiplier = 1000000;
      case 'd':
      case 'vnd':
        multiplier = 1;
      default:
        // Số trơn nhỏ hơn 1000 gần như chắc là nghìn ("cafe 35")
        multiplier = (!hasSep && base < 1000) ? 1000 : 1;
    }

    var value = base * multiplier;

    // "1tr5" = 1,5 triệu; "2k5" = 2.500
    if (tail != null && multiplier >= 1000) {
      final digits = tail.length;
      value += int.parse(tail) * multiplier / _pow10(digits);
    }

    if (value <= 0) return null;
    return value.roundToDouble();
  }

  static double _pow10(int n) {
    var r = 1.0;
    for (var i = 0; i < n; i++) {
      r *= 10;
    }
    return r;
  }
}
