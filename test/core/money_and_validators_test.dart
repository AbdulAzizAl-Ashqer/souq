import 'package:flutter_test/flutter_test.dart';
import 'package:mini_store/core/utils/money.dart';
import 'package:mini_store/core/utils/validators.dart';

void main() {
  group('formatPrice', () {
    test('formats cents as dollars with two decimals', () {
      expect(formatPrice(4500), r'$45.00');
      expect(formatPrice(7999), r'$79.99');
      expect(formatPrice(5), r'$0.05');
      expect(formatPrice(0), r'$0.00');
    });
  });

  group('Validators', () {
    test('email', () {
      expect(Validators.email('user@example.com'), isNull);
      expect(Validators.email('  user@example.com  '), isNull);
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email('a@b'), isNotNull);
    });

    test('password requires at least 8 characters', () {
      expect(Validators.password('12345678'), isNull);
      expect(Validators.password('1234567'), isNotNull);
      expect(Validators.password(null), isNotNull);
    });

    test('name requires at least 2 characters', () {
      expect(Validators.name('Al'), isNull);
      expect(Validators.name(' A '), isNotNull);
      expect(Validators.name(null), isNotNull);
    });
  });
}
