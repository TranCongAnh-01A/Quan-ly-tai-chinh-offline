import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mone_jour/core/constants/categories.dart';
import 'package:mone_jour/core/constants/wallets.dart';
import 'package:mone_jour/core/utils/quick_entry_parser.dart';
import 'package:mone_jour/core/utils/vietnamese_text.dart';

void main() {
  final now = DateTime(2026, 11, 23, 10);
  const momo = WalletInfo(
    key: 'w_momo',
    name: 'Momo',
    icon: Icons.wallet,
    iconKey: 'ewallet',
    color: Color(0xFF000000),
  );
  final wallets = [...defaultWallets, momo];
  final cats = [
    ...defaultExpenseCategories,
    const ExpenseCategory(
      id: 'c_pet',
      name: 'Thú cưng',
      icon: Icons.pets,
      color: Color(0xFF000000),
    ),
  ];

  QuickEntry p(String text, {Map<String, String> learned = const {}}) =>
      QuickEntryParser.parse(
        text,
        now: now,
        categories: cats,
        wallets: wallets,
        learnedCategories: learned,
      );

  test('Bỏ dấu tiếng Việt giữ nguyên độ dài', () {
    const s = 'Cà phê sữa Đá';
    expect(foldVietnamese(s), 'ca phe sua da');
    expect(foldVietnamese(s).length, s.length);
  });

  group('Số tiền', () {
    final cases = <String, double>{
      'cafe 35k': 35000,
      'cafe 35 k': 35000,
      'grab 52.000': 52000,
      'grab 52,000đ': 52000,
      'tiền nhà 3tr': 3000000,
      'laptop 1tr5': 1500000,
      'laptop 1.5tr': 1500000,
      'xe 2 triệu': 2000000,
      'trà sữa 45 nghìn': 45000,
      'phở 50 ngàn': 50000,
      'bánh 2k5': 2500,
      'cafe 35': 35000, // số trơn < 1000 hiểu là nghìn
      'điện 1250000': 1250000,
      'vàng 3 củ': 3000000,
    };
    cases.forEach((input, expected) {
      test('"$input" → $expected', () => expect(p(input).amount, expected));
    });

    test('Ưu tiên số có đơn vị: "2 ly cafe 50k"', () {
      expect(p('2 ly cafe 50k').amount, 50000);
    });

    test('Không có số thì amount null, chưa đủ để lưu', () {
      final e = p('ăn trưa');
      expect(e.amount, isNull);
      expect(e.isComplete, isFalse);
    });
  });

  group('Ngày', () {
    test('Mặc định hôm nay', () {
      expect(p('cafe 35k').date, DateTime(2026, 11, 23));
    });
    test('hôm qua / hqua / hôm kia', () {
      expect(p('cafe 35k hôm qua').date, DateTime(2026, 11, 22));
      expect(p('cafe 35k hqua').date, DateTime(2026, 11, 22));
      expect(p('cafe 35k hôm kia').date, DateTime(2026, 11, 21));
    });
    test('dd/mm và dd/mm/yy, không nhầm thành số tiền', () {
      final e = p('xăng 80k 20/11');
      expect(e.date, DateTime(2026, 11, 20));
      expect(e.amount, 80000);
      expect(p('sách 120k 3/1/25').date, DateTime(2025, 1, 3));
    });
    test('Ngày không tồn tại thì bỏ qua', () {
      expect(p('cafe 35k 31/2').date, DateTime(2026, 11, 23));
    });
  });

  group('Danh mục, thu/chi, ví', () {
    test('Từ khóa có dấu hoặc không dấu đều nhận', () {
      expect(p('cà phê 35k').categoryId, 'food');
      expect(p('ca phe 35k').categoryId, 'food');
      expect(p('grab 52k').categoryId, 'transport');
      expect(p('tiền điện 600k').categoryId, 'bills');
      expect(p('shopee 199k').categoryId, 'shopping');
    });

    test('Tên danh mục tự tạo thắng từ khóa', () {
      expect(p('thú cưng hạt 200k').categoryId, 'c_pet');
    });

    test('Ghi chú từng dùng → danh mục khi đó', () {
      final e = p('Highlands 55k', learned: {'highlands': 'entertainment'});
      expect(e.categoryId, 'entertainment');
    });

    test('Từ khóa thu nhập → khoản thu, danh mục Thu nhập', () {
      final e = p('lương 15tr');
      expect(e.isIncome, isTrue);
      expect(e.categoryId, defaultIncomeCategoryId);
      expect(p('+500k bạn trả').isIncome, isTrue);
    });

    test('Từ trùng khi bỏ dấu không làm nhầm thành khoản thu', () {
      expect(p('mua bàn 500k').isIncome, isFalse);
      expect(p('mua nhẫn 2tr').isIncome, isFalse);
      expect(p('quà dễ thương 200k').isIncome, isFalse);
    });

    test('Nhận ví theo tên và theo cụm ck / tiền mặt', () {
      expect(p('cafe 35k momo').walletKey, 'w_momo');
      expect(p('tiền nhà 3tr ck').walletKey, 'bank');
      expect(p('phở 50k tiền mặt').walletKey, 'cash');
      expect(p('phở 50k').walletKey, isNull);
    });

    test('Không đoán được danh mục thì để null', () {
      expect(p('xyz 10k').categoryId, isNull);
    });
  });

  test('Ghi chú giữ dấu, bỏ số tiền / ngày / ví', () {
    expect(p('cà phê sữa 35k hôm qua momo').note, 'Cà phê sữa');
    expect(p('tiền nhà 3tr ck').note, 'Tiền nhà');
  });
}
