import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/service/totp_service.dart';

void main() {
  const service = TotpService();

  test('Normal: generates RFC 6238 TOTP and parses otpauth URI', () {
    final t = DateTime.fromMillisecondsSinceEpoch(59 * 1000, isUtc: true);
    final sha1Token = TotpToken(
      issuer: 'RFC',
      accountName: 'user',
      secretKeyBase32: 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
      digits: 8,
      algorithm: TotpAlgorithm.sha1,
    );
    expect(service.generateTotp(sha1Token, timestamp: t), '94287082');

    final token = service.parseOtpAuthUri(
      'otpauth://totp/CADT:student@cadt.edu.kh?secret=JBSWY3DPEHPK3PXP&digits=6&period=30',
    );
    expect(token.issuer, 'CADT');
    expect(token.accountName, 'student@cadt.edu.kh');
    expect(token.digits, 6);
    expect(service.generateTotp(token, timestamp: t).length, 6);
  });

  test(
    'Invalid: rejects non-totp URI, missing secret, bad Base32, and bad period',
    () {
      expect(
        () => service.parseOtpAuthUri('https://example.com'),
        throwsFormatException,
      );

      expect(
        () => service.parseOtpAuthUri('otpauth://totp/CADT:user'),
        throwsFormatException,
      );

      expect(
        () => service.parseOtpAuthUri(
          'otpauth://totp/CADT:user?secret=INVALID_01',
        ),
        throwsFormatException,
      );

      expect(
        () => service.remainingSeconds(0, timestamp: DateTime.utc(2026, 3, 1)),
        throwsArgumentError,
      );
    },
  );

  test('Boundary: handles 30s window rollover and pre-epoch timestamp', () {
    final token = TotpToken(
      issuer: 'CADT',
      accountName: 'student',
      secretKeyBase32: 'JBSWY3DPEHPK3PXP',
    );

    final t0 = DateTime.utc(2026, 3, 1, 0, 0, 29);
    final t1 = DateTime.utc(2026, 3, 1, 0, 0, 30);

    expect(service.remainingSeconds(30, timestamp: t0), 1);
    expect(service.remainingSeconds(30, timestamp: t1), 30);
    expect(
      service.generateTotp(token, timestamp: t0),
      isNot(service.generateTotp(token, timestamp: t1)),
    );

    expect(
      () => service.generateTotp(
        token,
        timestamp: DateTime.fromMillisecondsSinceEpoch(-1, isUtc: true),
      ),
      throwsArgumentError,
    );
  });

  test('remainingSeconds returns 30 at :00 and 1 at :59', () {
    expect(
      service.remainingSeconds(30, timestamp: DateTime.utc(2026, 3, 1, 0, 0, 0)),
      30,
    );
    expect(
      service.remainingSeconds(30, timestamp: DateTime.utc(2026, 3, 1, 0, 0, 59)),
      1,
    );
  });
}
