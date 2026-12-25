import 'totp.dart';

class Account {
  // PART 1: Immutable fields stored for every saved login
  final String id; // Unique identifier used by Vault.findById(id)
  final String title; // Display name shown in the vault list (e.g. "CADT Student Portal")
  final String usernameOrEmail; // Login identifier (e.g. "student@cadt.edu.kh")
  final String password; // Secret login password (checked by SecurityService)
  final TotpToken? totpToken; // Optional 2FA token (null = no 2FA enabled)
  final DateTime passwordUpdatedAt; // Timestamp used to detect passwords older than 180 days

  Account({
    required this.id,
    required this.title,
    required this.usernameOrEmail,
    required this.password,
    this.totpToken,
    required this.passwordUpdatedAt,
  }) {
    if (id.trim().isEmpty || title.trim().isEmpty || usernameOrEmail.trim().isEmpty) {
      throw ArgumentError('Account id, title, and username cannot be empty.');
    }

    if (password.isEmpty) {
      throw ArgumentError('Password cannot be empty.');
    }
  }

  bool get has2FA => totpToken != null;
}
