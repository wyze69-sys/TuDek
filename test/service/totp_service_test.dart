// FILE: totp_service_test.dart
// PURPOSE: Unit tests for TotpService verifying offline 2FA code generation,
//   otpauth:// QR URI parsing, countdown math, and edge-case boundaries.
// COVERAGE PATTERN: Normal, Invalid, and Boundary cases (including official RFC 6238 test vector).
// HOW TO EXPLAIN: "Test 1 proves our TOTP math matches the official RFC 6238
//   standard vector ('94287082'), Test 2 checks malformed QR URIs and bad inputs,
//   and Test 3 tests the 30-second code rotation boundary and pre-epoch rejection."
import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/service/totp_service.dart';

void main() {
  const service = TotpService();

  // TEST 1 (Normal Case):
  // Proves our Base32 decoder + HMAC-SHA1 + dynamic truncation produces the exact
  // official RFC 6238 test output, and confirms QR URI parsing builds a working token.
  test('Normal: generates RFC 6238 TOTP and parses otpauth URI', () {
    // Official RFC 6238 Appendix B test vector:
    // secret = ASCII "12345678901234567890" (Base32: GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ)
    // timestamp = 59s, digits = 8, SHA-1 -> expected code MUST be '94287082'.
    final t = DateTime.fromMillisecondsSinceEpoch(59 * 1000, isUtc: true);
    final sha1Token = TotpToken(
      issuer: 'RFC',
      accountName: 'user',
      secretKeyBase32: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      digits: 8,
      algorithm: TotpAlgorithm.sha1,
    );
    expect(service.generateTotp(sha1Token, timestamp: t), '94287082');

    // Parse a typical student otpauth://totp/ QR URI and confirm extracted fields + 6-digit output.
    final token = service.parseOtpAuthUri(
      'otpauth://totp/CADT:student@cadt.edu.kh?secret=JBSWY3DPEHPK3PXP&digits=6&period=30',
    );
    expect(token.issuer, 'CADT');
    expect(token.accountName, 'student@cadt.edu.kh');
    expect(token.digits, 6);
    expect(service.generateTotp(token, timestamp: t).length, 6);
  });

  // TEST 2 (Invalid Case):
  // Proves malformed QR URIs, missing/corrupt secrets, and zero countdown periods fail safely.
  test(
    'Invalid: rejects non-totp URI, missing secret, bad Base32, and bad period',
    () {
      // Wrong scheme/host (https instead of otpauth://totp/)
      expect(
        () => service.parseOtpAuthUri('https://example.com'),
        throwsFormatException,
      );
      // Missing required ?secret=... parameter
      expect(
        () => service.parseOtpAuthUri('otpauth://totp/CADT:user'),
        throwsFormatException,
      );
      // Invalid Base32 characters ('_', '0', '1') inside secret
      expect(
        () => service.parseOtpAuthUri(
          'otpauth://totp/CADT:user?secret=INVALID_01',
        ),
        throwsFormatException,
      );
      // Zero periodSeconds cannot be used to divide or compute countdown
      expect(
        () => service.remainingSeconds(0, timestamp: DateTime.utc(2026, 3, 1)),
        throwsArgumentError,
      );
    },
  );

  // TEST 3 (Boundary Case):
  // Verifies exact 29s -> 30s rollover behavior and pre-1970 timestamp rejection.
  test('Boundary: handles 30s window rollover and pre-epoch timestamp', () {
    final token = TotpToken(
      issuer: 'CADT',
      accountName: 'student',
      secretKeyBase32: 'JBSWY3DPEHPK3PXP',
    );
    // t0 = :29 (last second of window 0), t1 = :30 (first second of window 1)
    final t0 = DateTime.utc(2026, 3, 1, 0, 0, 29);
    final t1 = DateTime.utc(2026, 3, 1, 0, 0, 30);

    // At :29, 1 second remains; at :30, countdown resets to 30 seconds and the 6-digit code rotates.
    expect(service.remainingSeconds(30, timestamp: t0), 1);
    expect(service.remainingSeconds(30, timestamp: t1), 30);
    expect(
      service.generateTotp(token, timestamp: t0),
      isNot(service.generateTotp(token, timestamp: t1)),
    );

    // -1 millisecond (before 1970-01-01 Unix epoch) must throw ArgumentError.
    expect(
      () => service.generateTotp(
        token,
        timestamp: DateTime.fromMillisecondsSinceEpoch(-1, isUtc: true),
      ),
      throwsArgumentError,
    );
  });
}
