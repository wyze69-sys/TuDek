// FILE: totp_service.dart
// PURPOSE: Implements offline 2FA code generation (RFC 6238 TOTP & RFC 4226 HOTP),
//   countdown timer calculation, and QR code otpauth:// URI parsing.
// OOP ROLE / RELATIONSHIP: Service Layer (stateless helper class) that consumes
//   and produces TotpToken models.
// HOW TO EXPLAIN: "TotpService works 100% offline because both the server and
//   TuDek know the same Base32 secret key and current UTC clock. It exposes
//   3 public operations: generateTotp, remainingSeconds, and parseOtpAuthUri,
//   backed by 2 private cryptographic helpers (_decodeBase32 and _generateHotp)."
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../model/totp.dart';

class TotpService {
  // Official RFC 4648 Base32 alphabet: index 0..31 matches the 5-bit value of each character.
  static const _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  const TotpService();




  // PART 1 (Private Helper): Converts a Base32 string into raw secret bytes (Uint8List)
  // HOW BIT PACKING WORKS:
  // - Base32 encodes 5 bits per character (because 2^5 = 32 symbols).
  // - Raw bytes are 8 bits each.
  // - We push 5 bits at a time into `buffer`; every time `bitsLeft >= 8`, we emit
  //   one 8-bit byte (`& 0xFF`) and keep any leftover bits for the next iteration.
  Uint8List _decodeBase32(String rawSecret) {
    final cleaned = normalizeTotpSecretBase32(rawSecret);
    final bytes = <int>[];
    int buffer = 0; // Temporary bit accumulator
    int bitsLeft = 0; // Count of valid unread bits currently in buffer

    for (int i = 0; i < cleaned.length; i++) {
      // Shift existing bits left by 5 and append the 5-bit value of cleaned[i].
      buffer = (buffer << 5) | _base32Alphabet.indexOf(cleaned[i]);
      bitsLeft += 5;

      // Once at least 8 bits are ready, extract the top 8 bits as a byte.
      if (bitsLeft >= 8) {
        bitsLeft -= 8;
        bytes.add((buffer >> bitsLeft) & 0xFF);
      }
    }

    return Uint8List.fromList(bytes);
  }





  // PART 2 (Private Helper): RFC 4226 HOTP (HMAC-Based One-Time Password)
  // Turns decoded secret bytes + a numeric time-step counter into a 6- or 8-digit code.
  String _generateHotp(
    Uint8List secretBytes,
    int counter, {
    required int digits,
    required TotpAlgorithm algorithm,
  }) {
    // Step 1: Pack the integer counter into an 8-byte big-endian byte array.
    // Starts from index 7 (least significant byte) down to index 0.
    // `& 0xFF` extracts the lowest 8 bits, then `value >>= 8` shifts to the next byte.
    final counterBytes = Uint8List(8);
    int value = counter;
    for (int i = 7; i >= 0; i--) {
      counterBytes[i] = value & 0xFF;
      value >>= 8;
    }

    // Step 2: Select the hash function matching the token's algorithm and compute HMAC.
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

    // Step 3: Dynamic Truncation (RFC 4226 Section 5.4)
    // - Take the low 4 bits of the last HMAC byte (`& 0x0F`) as an offset (0..15).
    // - Combine 4 bytes starting at `offset` into a 31-bit positive integer.
    // - WHY `& 0x7F` on the first byte: clears the top sign bit so the result is never negative.
    final offset = mac.last & 0x0F;
    final code =
        ((mac[offset] & 0x7F) << 24) |
        ((mac[offset + 1] & 0xFF) << 16) |
        ((mac[offset + 2] & 0xFF) << 8) |
        (mac[offset + 3] & 0xFF);

    // Step 4: Modulo 10^6 (6 digits) or 10^8 (8 digits), then zero-pad on the left
    // so codes like 42819 still display all 6 characters ("042819").
    final divisor = digits == 8 ? 100000000 : 1000000;
    return (code % divisor).toString().padLeft(digits, '0');
  }





  // PART 3 (Operation 1): Generates a Time-Based OTP code (RFC 6238)
  String generateTotp(TotpToken token, {required DateTime timestamp}) {
    // Step 1: Reject timestamps earlier than Unix epoch (1970-01-01T00:00:00Z).
    final unixEpoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    if (timestamp.isBefore(unixEpoch)) {
      throw ArgumentError('Timestamp cannot be before Unix epoch.');
    }

    // Step 2: Convert timestamp to Unix seconds, divide by period (30s or 60s)
    // using integer division (`~/`) to get the current time-step counter, then run HOTP.
    // EXAMPLE: t=0..29s -> step 0; t=30..59s -> step 1 (code changes every 30s).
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





  // PART 4 (Operation 2): Returns seconds remaining before the current OTP code rotates
  // EXAMPLE (periodSeconds = 30):
  // - At :29 -> 30 - (29 % 30) = 1s remaining (just before rollover)
  // - At :30 -> 30 - (30 % 30) = 30s remaining (fresh new window)
  int remainingSeconds(int periodSeconds, {required DateTime timestamp}) {
    if (periodSeconds <= 0) {
      throw ArgumentError('periodSeconds must be positive.');
    }

    final unixSeconds = timestamp.millisecondsSinceEpoch ~/ 1000;
    return periodSeconds - (unixSeconds % periodSeconds);
  }





  // PART 5 (Operation 3): Parses a scanned QR URI into a validated TotpToken
  // EXAMPLE: "otpauth://totp/CADT:student@cadt.edu.kh?secret=JBSWY3DPEHPK3PXP&digits=6&period=30"
  TotpToken parseOtpAuthUri(String rawUri) {
    // Step 1: Validate that the URI uses scheme "otpauth" and host "totp".
    final uri = Uri.tryParse(rawUri.trim());
    final isTotpUri =
        uri != null &&
        uri.scheme.toLowerCase() == 'otpauth' &&
        uri.host.toLowerCase() == 'totp';
    if (!isTotpUri) {
      throw const FormatException('Expected a valid otpauth://totp/ URI.');
    }

    // Step 2: Ensure the required "secret" query parameter is present and non-empty.
    final query = uri.queryParameters;
    final secret = query['secret'];
    if (secret == null || secret.trim().isEmpty) {
      throw const FormatException('Missing secret parameter.');
    }

    // Step 3: Parse the label in the path (e.g. "CADT:student@cadt.edu.kh").
    // If ':' exists, text before ':' is labelIssuer and text after ':' is accountName.
    final rawLabel = uri.pathSegments.isEmpty ? '' : uri.pathSegments.single;
    final colonIndex = rawLabel.indexOf(':');

    String labelIssuer = '';
    String accountName = rawLabel.trim();
    if (colonIndex >= 0) {
      labelIssuer = rawLabel.substring(0, colonIndex).trim();
      accountName = rawLabel.substring(colonIndex + 1).trim();
    }

    // Apply fallback priority for issuer: query['issuer'] -> labelIssuer -> 'Unknown'.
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

    // Step 4: Build TotpToken using RFC defaults (SHA1, 6 digits, 30 seconds)
    // when optional query parameters are omitted.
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
