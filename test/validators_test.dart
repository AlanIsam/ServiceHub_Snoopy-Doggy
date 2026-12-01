import 'package:flutter_test/flutter_test.dart';
import 'package:service_hub/validators.dart';

void main() {
  test('email', () {
    expect(validateEmail(null), 'Email is required');
    expect(validateEmail('a.b.com'), 'Enter a valid email');
    expect(validateEmail('a@b.com'), isNull);
  });

  test('password and confirm', () {
    expect(validatePassword(''), 'Password is required');
    expect(validatePassword('12345'), 'Password must be at least 6 characters');
    expect(validatePassword('123456'), isNull);
    expect(validateConfirm('a', 'b'), 'Passwords do not match');
    expect(validateConfirm('a', 'a'), isNull);
  });

  test('required', () {
    expect(validateRequired(' ', 'Title'), 'Title is required');
    expect(validateRequired('x', 'Title'), isNull);
  });

  test('auth error codes map to friendly text', () {
    expect(authMessage('invalid-credential'), 'Wrong email or password.');
    expect(authMessage('too-many-requests'), contains('blocked'));
    expect(authMessage('network-request-failed'), 'No internet connection.');
    expect(authMessage('weak-password'), 'Password is too weak.');
    expect(authMessage('invalid-email'), 'Email address is not valid.');
    expect(authMessage('other'), 'Something went wrong (other).');
  });
}
