import 'package:flutter_test/flutter_test.dart';
import 'package:mone_jour/core/utils/receipt_parser.dart';
import 'package:mone_jour/services/receipt_ocr_service.dart';

void main() {
  final now = DateTime(2026, 11, 23);
  ReceiptScan p(String text) => ReceiptParser.parse(text.split('\n'), now: now);

  test('Hóa đơn quán cà phê: bỏ qua tiền khách đưa và tiền thừa', () {
    final r = p('''
HIGHLANDS COFFEE
123 Nguyễn Huệ, Q.1
HÓA ĐƠN BÁN HÀNG
Ngày: 20/11/2026 08:15
Phin sữa đá      1   39.000
Bánh mì que      2   38.000
Tạm tính             77.000
Giảm giá             -7.000
Tổng cộng            70.000
Tiền khách đưa      100.000
Tiền thừa            30.000
''');
    expect(r.total, 70000);
    expect(r.totalFromKeyword, isTrue);
    expect(r.date, DateTime(2026, 11, 20));
    expect(r.merchant, 'Highlands Coffee');
  });

  test('"Khách phải trả" thắng "Thành tiền" và "Tổng cộng"', () {
    final r = p('''
BÁCH HÓA XANH
Thành tiền 250.000
Tổng cộng 250.000
VAT 8% 20.000
Khách phải trả 270.000
''');
    expect(r.total, 270000);
  });

  test('Nhãn và số bị OCR tách thành 2 dòng', () {
    final r = p('''
Circle K
TOTAL
45,000
CASH 50,000
CHANGE 5,000
''');
    expect(r.total, 45000);
  });

  test('Không dấu, có đơn vị đ / VND', () {
    expect(p('Tong thanh toan: 1.250.000d').total, 1250000);
    expect(p('Tổng tiền 89.000 VND').total, 89000);
    expect(p('Total 125000').total, 125000);
  });

  test('Không có từ khóa: lấy số lớn nhất, nhưng báo là không chắc', () {
    final r = p('''
Quán cơm Hương
Cơm sườn 45.000
Trà đá 5.000
55.000
''');
    expect(r.total, 55000);
    expect(r.totalFromKeyword, isFalse);
  });

  test('Không nhầm số điện thoại / mã số thuế thành tiền', () {
    final r = p('''
Nhà thuốc Long Châu
SĐT: 1800 6928
MST: 0315275368
Tổng cộng 132.000
''');
    expect(r.total, 132000);
    expect(r.merchant, 'Nhà thuốc Long Châu');
  });

  test('Ngày tương lai hoặc không hợp lệ bị bỏ qua', () {
    expect(p('Ngày 31/02/2026\nTổng 10.000').date, isNull);
    expect(p('Ngày 01/12/2027\nTổng 10.000').date, isNull);
    expect(p('05-11-26\nTổng 10.000').date, DateTime(2026, 11, 5));
  });

  test('Ảnh không có chữ gì hữu ích', () {
    expect(p('').isEmpty, isTrue);
    expect(p('abc').total, isNull);
  });

  test('Ghép nhãn cột trái và số cột phải thành 1 dòng', () {
    // ML Kit trả về lộn thứ tự: số tiền trước, nhãn sau, lệch nhau vài px
    final rows = ReceiptOcrService.groupIntoRows(const [
      OcrFragment('70.000', left: 300, top: 402, bottom: 422),
      OcrFragment('Tổng cộng', left: 20, top: 400, bottom: 420),
      OcrFragment('Tiền khách đưa', left: 20, top: 430, bottom: 450),
      OcrFragment('100.000', left: 300, top: 431, bottom: 451),
      OcrFragment('HIGHLANDS', left: 100, top: 10, bottom: 40),
    ]);
    expect(rows, [
      'HIGHLANDS',
      'Tổng cộng  70.000',
      'Tiền khách đưa  100.000',
    ]);
    expect(ReceiptParser.parse(rows, now: now).total, 70000);
  });
}

