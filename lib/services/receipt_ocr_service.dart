import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../core/utils/receipt_parser.dart';

/// 1 mẩu chữ OCR kèm vị trí trên ảnh.
class OcrFragment {
  final String text;
  final double left;
  final double top;
  final double bottom;

  const OcrFragment(this.text, {required this.left, required this.top, required this.bottom});

  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
}

/// Đọc chữ trên ảnh hóa đơn bằng ML Kit — chạy TRÊN MÁY, không gửi ảnh đi đâu.
class ReceiptOcrService {
  ReceiptOcrService._();

  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Null nếu nền tảng không hỗ trợ hoặc đọc lỗi.
  static Future<ReceiptScan?> scan(String imagePath) async {
    if (!supported) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(imagePath));
      final fragments = [
        for (final block in result.blocks)
          for (final line in block.lines)
            OcrFragment(
              line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              bottom: line.boundingBox.bottom,
            ),
      ];
      return ReceiptParser.parse(groupIntoRows(fragments));
    } catch (e) {
      debugPrint('Receipt OCR ERROR: $e');
      return null;
    } finally {
      await recognizer.close();
    }
  }

  /// Ghép các mẩu chữ nằm cùng hàng ngang thành 1 dòng, trái → phải.
  ///
  /// ML Kit hay tách "Tổng cộng" (cột trái) và "70.000" (cột phải) thành 2
  /// khối khác nhau, thậm chí trả về không theo thứ tự. Không ghép lại thì
  /// nhãn và số tiền không còn nằm cùng dòng để ReceiptParser nhận ra.
  @visibleForTesting
  static List<String> groupIntoRows(List<OcrFragment> fragments) {
    final sorted = [...fragments]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final rows = <List<OcrFragment>>[];
    for (final f in sorted) {
      final last = rows.isEmpty ? null : rows.last;
      if (last != null) {
        final ref = last.first;
        // Cùng hàng nếu tâm lệch nhau ít hơn nửa chiều cao dòng
        final tolerance = (ref.height < f.height ? ref.height : f.height) / 2;
        if ((f.centerY - ref.centerY).abs() <= tolerance) {
          last.add(f);
          continue;
        }
      }
      rows.add([f]);
    }
    return [
      for (final row in rows)
        (row..sort((a, b) => a.left.compareTo(b.left)))
            .map((f) => f.text)
            .join('  '),
    ];
  }
}
