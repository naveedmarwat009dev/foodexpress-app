import 'package:flutter_test/flutter_test.dart';
import 'package:foodexpress/models/food.dart';
import 'package:foodexpress/models/user.dart';
import 'package:foodexpress/utils/formatters.dart';

void main() {
  group('formatters', () {
    test('money adds thousands separators', () {
      expect(money(1250), 'Rs. 1,250');
      expect(money(100), 'Rs. 100');
      expect(money(1234567), 'Rs. 1,234,567');
    });

    test('server timestamps are parsed as UTC', () {
      final d = parseServerTime('2026-11-26 05:58:16');
      expect(d.toUtc().hour, 5);
      expect(d.toUtc().minute, 58);
    });

    test('pickup timeline skips the rider step', () {
      expect(OrderStatusInfo.steps(false).contains('out_for_delivery'), isFalse);
      expect(OrderStatusInfo.steps(true).contains('out_for_delivery'), isTrue);
    });
  });

  group('models', () {
    test('Food round-trips through JSON', () {
      final f = Food.fromJson({
        'id': 1,
        'name': 'Zinger Burger',
        'price': 350,
        'category': 'Burgers',
        'category_id': 1,
        'is_veg': false,
        'is_favorite': true,
      });
      expect(f.price, 350.0);
      expect(Food.fromJson(f.toJson()).isFavorite, isTrue);
    });

    test('User initials', () {
      final u = User.fromJson({'id': 1, 'name': 'Ali Wajid', 'email': 'a@b.c', 'role': 'admin'});
      expect(u.initials, 'AW');
      expect(u.isAdmin, isTrue);
    });
  });
}
