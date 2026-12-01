final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(String? value) {
  if (value == null || value.trim().isEmpty) return 'Email is required';
  if (!_emailPattern.hasMatch(value.trim())) return 'Enter a valid email';
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Password is required';
  if (value.length < 6) return 'Password must be at least 6 characters';
  return null;
}

String? validateConfirm(String? value, String password) =>
    value != password ? 'Passwords do not match' : null;

String? validateRequired(String? value, String field) =>
    (value == null || value.trim().isEmpty) ? '$field is required' : null;

/// Friendly text for FirebaseAuthException codes.
String authMessage(String code) => switch (code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'Wrong email or password.',
  'email-already-in-use' => 'An account already exists for this email.',
  'weak-password' => 'Password is too weak.',
  'invalid-email' => 'Email address is not valid.',
  'too-many-requests' => 'Account temporarily blocked. Try again later.',
  'network-request-failed' => 'No internet connection.',
  _ => 'Something went wrong ($code).',
};
