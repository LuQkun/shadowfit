import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadowfit/password_hasher.dart';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('PasswordHasher', () {
    test('PBKDF2-HMAC-SHA256 matches the RFC 7914 test vectors', () {
      expect(
        hex(PasswordHasher.pbkdf2(utf8.encode('passwd'), utf8.encode('salt'), 1, 64)),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
        '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
      );
      expect(
        hex(PasswordHasher.pbkdf2(utf8.encode('Password'), utf8.encode('NaCl'), 80000, 64)),
        '4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56'
        'a1d425a1225833549adb841b51c9b3176a272bdebba1d078478f62b397f33c8d',
      );
    });

    test('produces the same hash string as Django', () {
      expect(
        PasswordHasher.hash('correct horse battery staple',
            iterations: 1000, salt: 'abcdefghijklmnopqrstuv'),
        'pbkdf2_sha256\$1000\$abcdefghijklmnopqrstuv\$7g09gCC/g1P5ACeEb8xx77VaL+guiGRutJE6Ai8cR90=',
      );
    });

    test('verifies the right password and rejects others', () {
      final stored = PasswordHasher.hash('correct horse', iterations: 1000);
      expect(PasswordHasher.verify('correct horse', stored), isTrue);
      expect(PasswordHasher.verify('correct horse ', stored), isFalse);
      expect(PasswordHasher.verify('Correct horse', stored), isFalse);
      expect(PasswordHasher.verify('', stored), isFalse);
    });

    test('uses a new random salt for every hash', () {
      final a = PasswordHasher.hash('same password', iterations: 1000);
      final b = PasswordHasher.hash('same password', iterations: 1000);
      expect(a, isNot(b));
      expect(a.split('\$')[2], hasLength(22));
    });

    test('never matches plain text or broken values', () {
      expect(PasswordHasher.verify('plain-text', 'plain-text'), isFalse);
      expect(PasswordHasher.verify('x', 'pbkdf2_sha256\$abc\$salt\$aGFzaA=='), isFalse);
      expect(PasswordHasher.verify('x', 'pbkdf2_sha256\$0\$salt\$aGFzaA=='), isFalse);
      expect(PasswordHasher.verify('x', 'pbkdf2_sha256\$1000\$salt\$%%%'), isFalse);
      expect(PasswordHasher.verify('x', 'pbkdf2_sha256\$1000\$salt\$'), isFalse);
      expect(PasswordHasher.verify('x', 'md5\$1000\$salt\$aGFzaA=='), isFalse);
    });

    test('flags hashes that need upgrading', () {
      expect(PasswordHasher.isHash('plain-text'), isFalse);
      expect(PasswordHasher.needsRehash('plain-text'), isTrue);
      expect(PasswordHasher.needsRehash(PasswordHasher.hash('x', iterations: 1000)), isTrue);
      expect(
        PasswordHasher.needsRehash('pbkdf2_sha256\$${PasswordHasher.iterations}\$salt\$aGFzaA=='),
        isFalse,
      );
    });
  });
}
