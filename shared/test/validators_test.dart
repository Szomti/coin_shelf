import 'package:shared/shared.dart';
import 'package:test/test.dart';

void main() {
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
