import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../model/totp.dart';

class TotpService {
  static const _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  const TotpService();

  Uint8List _decodeBase32(String rawSecret) {
    final cleaned = normalizeTotpSecretBase32(rawSecret);
    final bytes = <int>[];
    int buffer = 0;
    int bitsLeft = 0;

    for (int i = 0; i < cleaned.length; i++) {
      buffer = (buffer << 5) | _base32Alphabet.indexOf(cleaned[i]);
      bitsLeft += 5;

      if (bitsLeft >= 8) {
        bitsLeft -= 8;
        bytes.add((buffer >> bitsLeft) & 0xFF);
      }
    }

    return Uint8List.fromList(bytes);
  }

  String _generateHotp(
    Uint8List secretBytes,
    int counter, {
    required int digits,
    required TotpAlgorithm algorithm,
  }) {
    final counterBytes = Uint8List(8);
    int value = counter;
    for (int i = 7; i >= 0; i--) {
      counterBytes[i] = value & 0xFF;
      value >>= 8;
    }

    final Hash hash;
    switch (algorithm) {
      case TotpAlgorithm.sha1:
        hash = sha1;
      case TotpAlgorithm.sha256:
        hash = sha256;
      case TotpAlgorithm.sha512:
        hash = sha512;
    }

    final mac = Hmac(hash, secretBytes).convert(counterBytes).bytes;

    final offset = mac.last & 0x0F;
    final code =
        ((mac[offset] & 0x7F) << 24) |
        ((mac[offset + 1] & 0xFF) << 16) |
        ((mac[offset + 2] & 0xFF) << 8) |
        (mac[offset + 3] & 0xFF);

    final divisor = digits == 8 ? 100000000 : 1000000;
    return (code % divisor).toString().padLeft(digits, '0');
  }

  String generateTotp(TotpToken token, {required DateTime timestamp}) {
    final unixEpoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    if (timestamp.isBefore(unixEpoch)) {
      throw ArgumentError('Timestamp cannot be before Unix epoch.');
    }

    final unixSeconds = timestamp.millisecondsSinceEpoch ~/ 1000;
    final step = unixSeconds ~/ token.periodSeconds;
    final secretBytes = _decodeBase32(token.secretKeyBase32);

    return _generateHotp(
      secretBytes,
      step,
      digits: token.digits,
      algorithm: token.algorithm,
    );
  }

  int remainingSeconds(int periodSeconds, {required DateTime timestamp}) {
    if (periodSeconds <= 0) {
      throw ArgumentError('periodSeconds must be positive.');
    }

    final unixSeconds = timestamp.millisecondsSinceEpoch ~/ 1000;
    return periodSeconds - (unixSeconds % periodSeconds);
  }

  TotpToken parseOtpAuthUri(String rawUri) {
    final uri = Uri.tryParse(rawUri.trim());
    final isTotpUri =
        uri != null &&
        uri.scheme.toLowerCase() == 'otpauth' &&
        uri.host.toLowerCase() == 'totp';
    if (!isTotpUri) {
      throw const FormatException('Expected a valid otpauth://totp/ URI.');
    }

    final query = uri.queryParameters;
    final secret = query['secret'];
    if (secret == null || secret.trim().isEmpty) {
      throw const FormatException('Missing secret parameter.');
    }

    final rawLabel = uri.pathSegments.isEmpty ? '' : uri.pathSegments.single;
    final colonIndex = rawLabel.indexOf(':');

    String labelIssuer = '';
    String accountName = rawLabel.trim();
    if (colonIndex >= 0) {
      labelIssuer = rawLabel.substring(0, colonIndex).trim();
      accountName = rawLabel.substring(colonIndex + 1).trim();
    }

    String issuer = (query['issuer'] ?? '').trim();
    if (issuer.isEmpty) {
      issuer = labelIssuer;
    }
    if (issuer.isEmpty) {
      issuer = 'Unknown';
    }
    if (accountName.isEmpty) {
      accountName = 'account';
    }

    return TotpToken(
      issuer: issuer,
      accountName: accountName,
      secretKeyBase32: secret,
      algorithm: TotpAlgorithm.fromString(query['algorithm'] ?? 'SHA1'),
      digits: int.parse(query['digits'] ?? '6'),
      periodSeconds: int.parse(query['period'] ?? '30'),
    );
  }
}
