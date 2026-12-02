/// Client-side password check from web/shared/auth-ui.js (the server enforces the same rule).
String? passwordProblem(String pw) {
  if (pw.length < 8) return 'Password must be at least 8 characters';
  if (!RegExp('[a-z]', caseSensitive: false).hasMatch(pw) || !RegExp(r'\d').hasMatch(pw)) return 'Use at least one letter and one number';
  return null;
}

/// Strength meter 0–4 (auth-ui.js strength()).
int passwordStrength(String pw) {
  var n = 0;
  if (pw.length >= 8) n++;
  if (pw.length >= 12) n++;
  if (RegExp('[a-z]', caseSensitive: false).hasMatch(pw) && RegExp(r'\d').hasMatch(pw)) n++;
  if (RegExp('[^a-z0-9]', caseSensitive: false).hasMatch(pw) || (RegExp('[A-Z]').hasMatch(pw) && RegExp('[a-z]').hasMatch(pw))) n++;
  return n;
}
