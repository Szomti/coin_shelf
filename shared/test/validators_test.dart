import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
  collectionTests();
  test('validateEmail', () {
    expect(validateEmail('a@b.pl'), isNull);
    expect(validateEmail(' user.name+x@example.com '), isNull);
    for (final bad in [null, '', '  ', 'abc', 'a@b', 'a b@c.pl', '@c.pl']) {
      expect(validateEmail(bad), isNotNull, reason: '$bad');
    }
    expect(validateEmail('${'a' * 250}@b.pl'), isNotNull);
  });

  test('validatePassword', () {
    expect(validatePassword('abcdefg1'), isNull);
    expect(validatePassword('zażółć123'), isNull);
    for (final bad in [null, '', 'short1', 'onlyletters', '12345678']) {
      expect(validatePassword(bad), isNotNull, reason: '$bad');
    }
    expect(validatePassword('a1${'x' * 71}'), isNotNull); // > 72 bytes
  });

  test('validateLoginPassword only requires presence', () {
    expect(validateLoginPassword('x'), isNull);
    expect(validateLoginPassword(''), isNotNull);
  });

  test('validateDisplayName', () {
    expect(validateDisplayName('Jo'), isNull);
    expect(validateDisplayName('J'), isNotNull);
    expect(validateDisplayName(' '), isNotNull);
    expect(validateDisplayName('x' * 41), isNotNull);
  });

  test('request DTOs tolerate missing and wrongly typed fields', () {
    final r = RegisterRequest.fromJson({'email': 5, 'password': 'p'});
    expect(r.email, '');
    expect(r.displayName, '');
    expect(r.password, 'p');
  });
}

void collectionTests() {
  test('quantity', () {
    expect(validateQuantity('1'), isNull);
    expect(validateQuantity('9999'), isNull);
    for (final bad in [null, '', '0', '10000', 'x', '1.5']) {
      expect(validateQuantity(bad), isNotNull, reason: '$bad');
    }
  });

  test('price parsing and validation', () {
    expect(parsePriceToMinor('12'), 1200);
    expect(parsePriceToMinor('12.5'), 1250);
    expect(parsePriceToMinor('12,05'), 1205);
    expect(parsePriceToMinor('12.345'), isNull);
    expect(parsePriceToMinor('-1'), isNull);
    expect(validatePrice(''), isNull);
    expect(validatePrice('1000000'), isNull);
    expect(validatePrice('1000000.01'), isNotNull);
    expect(validatePrice('abc'), isNotNull);
  });

  test('notes', () {
    expect(validateNotes(null), isNull);
    expect(validateNotes('a' * 500), isNull);
    expect(validateNotes('a' * 501), isNotNull);
  });

  test('dates', () {
    expect(formatDate(parseDate('2026-02-28')), '2026-02-28');
    expect(parseDate('2026-02-31'), isNull);
    expect(parseDate('26-1-1'), isNull);
    expect(parseDate(null), isNull);
  });

  test('CollectionItemRequest reports wrong types', () {
    final r = CollectionItemRequest.fromJson({
      'coinId': '5',
      'quantity': 2,
      'acquiredOn': '2026-13-01',
      'notes': 4,
    });
    expect(r.typeErrors.keys, containsAll(['coinId', 'acquiredOn', 'notes']));
    expect(r.quantity, 2);
  });
}
