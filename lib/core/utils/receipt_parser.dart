import 'vietnamese_text.dart';

/// Thông tin đọc được từ chữ trên hóa đơn (OCR).
class ReceiptScan {
  /// Tổng tiền phải trả. Null nếu không tìm được.
  final double? total;
  final DateTime? date;

  /// Tên cửa hàng đoán được (dòng chữ đầu tiên có nghĩa).
  final String? merchant;

  /// true nếu [total] lấy từ dòng có chữ "tổng/thanh toán…"; false nếu chỉ
  /// là số lớn nhất tìm thấy — UI nên nhắc người dùng kiểm tra kỹ hơn.
  final bool totalFromKeyword;

  const ReceiptScan({
    this.total,
    this.date,
    this.merchant,
    this.totalFromKeyword = false,
  });

  bool get isEmpty => total == null && date == null && merchant == null;
}

/// Đọc tổng tiền / ngày / tên quán từ các dòng chữ OCR của hóa đơn Việt Nam.
///
/// Không dựa vào mẫu hóa đơn cụ thể nào, chỉ dùng từ khóa:
///   - Dòng "khách phải trả / tổng thanh toán / cần thanh toán" ưu tiên nhất,
///     rồi "tổng cộng / tổng tiền / total", rồi "thành tiền".
///   - Bỏ các dòng "tiền khách đưa / tiền thừa / trả lại": số ở đó thường
///     LỚN HƠN tổng tiền và là cái bẫy phổ biến nhất.
///   - Không có từ khóa → lấy số tiền lớn nhất còn lại.
class ReceiptParser {
  ReceiptParser._();

  /// Từ khóa tổng tiền (đã bỏ dấu), nhóm đầu ưu tiên cao nhất.
  static const List<List<String>> _totalKeywords = [
    [
      'khach phai tra', 'khach can tra', 'tong thanh toan', 'can thanh toan',
      'phai thanh toan', 'thanh toan', 'grand total', 'amount due',
    ],
    ['tong cong', 'tong tien', 'tong so tien', 'tong', 'total'],
    ['thanh tien'],
  ];

  static const List<String> _excludeKeywords = [
    'khach dua', 'tien khach', 'tien mat', 'tien thua', 'tra lai', 'thoi lai',
    'change', 'cash', 'giam gia', 'chiet khau', 'discount', 'vat', 'thue',
    'tam tinh', 'subtotal', 'sub total', 'diem', 'point', 'so luong', 'sl',
    'don gia', 'mst', 'ma so thue', 'sdt', 'dien thoai', 'tel', 'hotline',
  ];

  static const List<String> _notMerchant = [
    'hoa don', 'phieu', 'bill', 'receipt', 'invoice', 'dia chi', 'dc',
    'sdt', 'tel', 'mst', 'ngay', 'gio', 'thu ngan', 'ban', 'so',
  ];

  /// Số tiền: 125.000 / 125,000 / 1.250.000 / 125000 (≥ 4 chữ số liền).
  static final RegExp _money = RegExp(
    r'(?<![\d.,])(\d{1,3}(?:[.,]\d{3})+|\d{4,9})(?![\d])(?:[.,]0{1,2}(?!\d))?',
  );

  static final RegExp _date =
      RegExp(r'(?<!\d)(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})(?!\d)');

  static ReceiptScan parse(List<String> lines, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final cleaned =
        lines.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    final folded = cleaned.map(normalizeForMatch).toList();

    // ── Tổng tiền theo từ khóa ──
    double? total;
    var fromKeyword = false;
    for (final group in _totalKeywords) {
      for (var i = 0; i < cleaned.length && total == null; i++) {
        final f = folded[i];
        if (!group.any((k) => _hasWord(f, k))) continue;
        if (_excludeKeywords.any((k) => _hasWord(f, k))) continue;
        // Số nằm cùng dòng, hoặc dòng kế (OCR hay tách nhãn và số)
        total = _lastAmount(cleaned[i]);
        if (total == null && i + 1 < cleaned.length &&
            !_excludeKeywords.any((k) => _hasWord(folded[i + 1], k))) {
          total = _lastAmount(cleaned[i + 1]);
        }
      }
      if (total != null) {
        fromKeyword = true;
        break;
      }
    }

    // ── Không có từ khóa: số lớn nhất ngoài các dòng bị loại ──
    if (total == null) {
      for (var i = 0; i < cleaned.length; i++) {
        if (_excludeKeywords.any((k) => _hasWord(folded[i], k))) continue;
        if (_date.hasMatch(cleaned[i]) && _amounts(cleaned[i]).length <= 1) {
          continue; // dòng ngày giờ
        }
        for (final a in _amounts(cleaned[i])) {
          if (total == null || a > total) total = a;
        }
      }
    }

    // ── Ngày ──
    DateTime? date;
    for (final line in cleaned) {
      final m = _date.firstMatch(line);
      if (m == null) continue;
      final d = int.parse(m.group(1)!);
      final mo = int.parse(m.group(2)!);
      var y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      if (mo < 1 || mo > 12 || d < 1 || d > DateTime(y, mo + 1, 0).day) {
        continue;
      }
      final candidate = DateTime(y, mo, d);
      // Ngày ở tương lai hoặc quá xa → OCR đọc nhầm
      if (candidate.isAfter(today.add(const Duration(days: 1))) ||
          candidate.isBefore(DateTime(today.year - 2))) {
        continue;
      }
      date = candidate;
      break;
    }

    // ── Tên quán: dòng đầu có ≥ 3 chữ cái, không phải nhãn/địa chỉ ──
    String? merchant;
    for (var i = 0; i < cleaned.length && i < 6; i++) {
      final letters = RegExp(r'[a-z]').allMatches(folded[i]).length;
      if (letters < 3) continue;
      if (_notMerchant.any((k) => _hasWord(folded[i], k))) continue;
      if (_amounts(cleaned[i]).isNotEmpty) continue;
      merchant = _titleCase(cleaned[i]);
      break;
    }

    return ReceiptScan(
      total: total,
      date: date,
      merchant: merchant,
      totalFromKeyword: fromKeyword,
    );
  }

  static List<double> _amounts(String line) {
    final result = <double>[];
    for (final m in _money.allMatches(line)) {
      final v = double.tryParse(m.group(1)!.replaceAll(RegExp(r'[.,]'), ''));
      // Bỏ số quá nhỏ (số lượng, %) và quá lớn (mã số, số điện thoại)
      if (v != null && v >= 1000 && v < 1e9) result.add(v);
    }
    return result;
  }

  /// Số tiền cuối dòng — trên hóa đơn số tiền thường nằm bên phải nhãn.
  static double? _lastAmount(String line) {
    final all = _amounts(line);
    return all.isEmpty ? null : all.last;
  }

  static bool _hasWord(String folded, String word) =>
      RegExp('(^|[^a-z0-9])${RegExp.escape(word)}(?![a-z0-9])')
          .hasMatch(folded);

  /// "HIGHLANDS COFFEE" → "Highlands Coffee" (OCR hay ra toàn chữ hoa).
  static String _titleCase(String s) {
    if (s.toUpperCase() != s) return s;
    return s
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
