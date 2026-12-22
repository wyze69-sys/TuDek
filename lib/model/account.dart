// FILE: account.dart
// PURPOSE: Represents one saved login entry inside the TuDek password vault.
// OOP ROLE / RELATIONSHIP: Entity + Composition (Account ◆─ TotpToken?).
//   An Account owns an optional 2FA token (TotpToken?). If the user deletes
//   the Account from the vault, its attached 2FA token is deleted with it.
// HOW TO EXPLAIN: "Account is our core login model. All fields are final
//   (immutable) so saved credentials cannot be changed accidentally, and it
//   uses composition to hold an optional 2FA token plus constructor validation."
import 'totp.dart';

class Account {
  // PART 1: Immutable fields stored for every saved login
  final String id; // Unique identifier used by Vault.findById(id)
  final String
  title; // Display name shown in the vault list (e.g. "CADT Student Portal")
  final String usernameOrEmail; // Login identifier (e.g. "student@cadt.edu.kh")
  final String password; // Secret login password (checked by SecurityService)
  final TotpToken? totpToken; // Optional 2FA token (null = no 2FA enabled)
  final DateTime
  passwordUpdatedAt; // Timestamp used to detect passwords older than 180 days

  // PART 2: Constructor with defensive input validation (guard clauses)
  // Runs every time an Account object is created, rejecting invalid data immediately.
  Account({
    required this.id,
    required this.title,
    required this.usernameOrEmail,
    required this.password,
    this.totpToken,
    required this.passwordUpdatedAt,
  }) {
    // WHY .trim().isEmpty here: rejects blank or spaces-only strings like "   "
    // for metadata fields that must contain visible text.
    if (id.trim().isEmpty ||
        title.trim().isEmpty ||
        usernameOrEmail.trim().isEmpty) {
      throw ArgumentError('Account id, title, and username cannot be empty.');
    }
    // WHY password.isEmpty (WITHOUT .trim()): spaces can intentionally be part
    // of a strong passphrase, so we only reject a completely empty "" string.
    if (password.isEmpty) {
      throw ArgumentError('Password cannot be empty.');
    }
  }

  // PART 3: Computed getter for 2FA status
  // WHY a getter instead of storing a separate `bool has2FA` field:
  // computing `totpToken != null` guarantees it can never get out of sync
  // with whether a TotpToken object is actually attached.
  bool get has2FA => totpToken != null;
}
