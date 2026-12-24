import 'totp.dart';

class Account {
  final String id;
  final String title;
  final String usernameOrEmail;
  final String password;
  final TotpToken? totpToken;
  final DateTime passwordUpdatedAt;

  Account({
    required this.id,
    required this.title,
    required this.usernameOrEmail,
    required this.password,
    this.totpToken,
    required this.passwordUpdatedAt,
  }) {
    if (id.trim().isEmpty ||
        title.trim().isEmpty ||
        usernameOrEmail.trim().isEmpty) {
      throw ArgumentError('Account id, title, and username cannot be empty.');
    }

    if (password.isEmpty) {
      throw ArgumentError('Password cannot be empty.');
    }
  }

  bool get has2FA => totpToken != null;
}
