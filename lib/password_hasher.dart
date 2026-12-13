// ============================================================
// password_hasher.dart – Salted password hashing
// PBKDF2-HMAC-SHA256 (RFC 8018), stored as
//   pbkdf2_sha256$<iterations>$<salt>$<base64 hash>
// (the same format Django uses)
// ============================================================

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class PasswordHasher {
  static const algorithm = 'pbkdf2_sha256';

  /// OWASP's recommended minimum for PBKDF2-HMAC-SHA256.
  /// Raise it over time: older hashes are upgraded at the next login.
  static const iterations = 600000;

  static const _saltChars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// Hashes [password] with a new random salt.
  static String hash(String password, {int iterations = iterations, String? salt}) {
    salt ??= _newSalt();
    final key = pbkdf2(utf8.encode(password), utf8.encode(salt), iterations, 32);
    return '$algorithm\$$iterations\$$salt\$${base64.encode(key)}';
  }

  /// True if [password] matches the stored [encoded] hash.
  /// Anything that isn't a hash from this class never matches.
  static bool verify(String password, String encoded) {
    final parts = encoded.split('\$');
    if (parts.length != 4 || parts[0] != algorithm) return false;
    final rounds = int.tryParse(parts[1]);
    if (rounds == null || rounds < 1) return false;
    final List<int> expected;
    try {
      expected = base64.decode(parts[3]);
    } on FormatException {
      return false;
    }
    if (expected.isEmpty) return false;
    final actual =
        pbkdf2(utf8.encode(password), utf8.encode(parts[2]), rounds, expected.length);
    return _sameBytes(actual, expected);
  }

  /// True if [encoded] looks like a hash made by this class.
  static bool isHash(String encoded) => encoded.startsWith('$algorithm\$');

  /// True if [encoded] should be re-hashed with today's settings.
  static bool needsRehash(String encoded) {
    final parts = encoded.split('\$');
    if (parts.length != 4 || parts[0] != algorithm) return true;
    return (int.tryParse(parts[1]) ?? 0) < iterations;
  }

  /// PBKDF2 with HMAC-SHA256 as the pseudorandom function.
  static Uint8List pbkdf2(List<int> password, List<int> salt, int rounds, int length) {
    final hmac = Hmac(sha256, password);
    final out = Uint8List(length);
    for (var block = 1, pos = 0; pos < length; block++) {
      var u = hmac.convert([
        ...salt,
        block >> 24 & 0xff,
        block >> 16 & 0xff,
        block >> 8 & 0xff,
        block & 0xff,
      ]).bytes;
      final t = Uint8List.fromList(u);
      for (var i = 1; i < rounds; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      final n = min(t.length, length - pos);
      out.setRange(pos, pos + n, t);
      pos += n;
    }
    return out;
  }

  // Compares every byte, so the time taken doesn't reveal where they differ.
  static bool _sameBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String _newSalt() {
    final random = Random.secure();
    return String.fromCharCodes(List.generate(
        22, (_) => _saltChars.codeUnitAt(random.nextInt(_saltChars.length))));
  }
}
