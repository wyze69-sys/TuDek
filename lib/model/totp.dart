// FILE: totp.dart
// PURPOSE: Stores offline 2FA (Time-based One-Time Password) configuration and
//   cleans/validates Base32 secret keys before any OTP code is generated.
// OOP ROLE / RELATIONSHIP: Value Model owned by Account via Composition
//   (Account ◆─ TotpToken?).
// HOW TO EXPLAIN: "TotpToken holds the 2FA secret key, refresh period (30s or
//   60s), code length (6 or 8 digits), and hash algorithm. Its constructor
//   cleans and validates the Base32 secret automatically so invalid keys fail early."

// PART 1: Supported HMAC hash algorithms for RFC 6238 TOTP generation
enum TotpAlgorithm {
  sha1, // Standard default used by Google Authenticator, GitHub, CADT, etc.
  sha256, // Stronger SHA-2 256-bit hash (supported by otpauth:// QR URIs)
  sha512; // Stronger SHA-2 512-bit hash

  // Converts text parsed from a QR code (e.g. "sha-1", "SHA1", "sha256")
  // into a type-safe TotpAlgorithm enum value.
  static TotpAlgorithm fromString(String raw) {
    // Step 1: Trim spaces, convert to uppercase, and remove '-' so both
    // "SHA-1" and "SHA1" map cleanly to the same case.
    switch (raw.trim().toUpperCase().replaceAll('-', '')) {
      case 'SHA1':
        return TotpAlgorithm.sha1;
      case 'SHA256':
        return TotpAlgorithm.sha256;
      case 'SHA512':
        return TotpAlgorithm.sha512;
      default:
        // Reject unsupported algorithms (like MD5) with a FormatException.
        throw const FormatException('Unsupported TOTP algorithm.');
    }
  }
}

// PART 2: Base32 secret key normalization and validation helper
// EXAMPLE: "jbsw y3dp-ehpk=3pxp" -> "JBSWY3DPEHPK3PXP"
String normalizeTotpSecretBase32(String rawSecret) {
  // Step 1: Strip whitespace (\s), '=' padding, and '-' separators, then uppercase.
  // Users often type or paste 2FA setup keys in 4-character groups with spaces or dashes.
  final cleaned = rawSecret.replaceAll(RegExp(r'[\s=-]'), '').toUpperCase();

  // Step 2: Validate against RFC 4648 Base32 alphabet: only A-Z and digits 2-7.
  // WHY no 0, 1, 8, 9: Base32 excludes 0/1/8/9 because they look like O/I/B
  // when humans read or type setup keys by hand.
  if (cleaned.isEmpty || !RegExp(r'^[A-Z2-7]+$').hasMatch(cleaned)) {
    throw const FormatException('Invalid Base32 secret.');
  }
  return cleaned;
}

// PART 3: TotpToken model embedded inside an Account
class TotpToken {
  final String issuer; // Service provider name (e.g. "CADT", "GitHub")
  final String
  accountName; // User label for the token (e.g. "student@cadt.edu.kh")
  final String secretKeyBase32; // Normalized uppercase Base32 secret key
  final int periodSeconds; // How often the code rotates: 30s (standard) or 60s
  final int digits; // Number of digits in the OTP code: 6 (standard) or 8
  final TotpAlgorithm algorithm; // HMAC hash algorithm (defaults to SHA-1)

  // Initializer list runs BEFORE the constructor body: it cleans and validates
  // secretKeyBase32 first so only a valid Base32 key can ever be stored.
  TotpToken({
    required this.issuer,
    required this.accountName,
    required String secretKeyBase32,
    this.periodSeconds = 30,
    this.digits = 6,
    this.algorithm = TotpAlgorithm.sha1,
  }) : secretKeyBase32 = normalizeTotpSecretBase32(secretKeyBase32) {
    // Constructor body checks remaining invariants:
    // 1. Issuer and accountName must contain visible non-space characters.
    if (issuer.trim().isEmpty || accountName.trim().isEmpty) {
      throw ArgumentError('Token issuer and accountName cannot be empty.');
    }
    // 2. Period must follow standard TOTP intervals (30s or 60s).
    if (periodSeconds != 30 && periodSeconds != 60) {
      throw ArgumentError('TOTP period must be 30 or 60 seconds.');
    }
    // 3. OTP code length must be either 6 digits or 8 digits.
    if (digits != 6 && digits != 8) {
      throw ArgumentError('TOTP digits must be 6 or 8.');
    }
  }
}
