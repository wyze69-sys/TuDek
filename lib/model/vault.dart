import 'account.dart';

class Vault {
  final List<Account> accounts;

  const Vault({required this.accounts});

  bool get isEmpty => accounts.isEmpty;

  Account? findById(String id) => accounts.where((a) => a.id == id).firstOrNull;

  List<Account> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return accounts;
    return accounts
        .where(
          (a) =>
              a.title.toLowerCase().contains(q) ||
              a.usernameOrEmail.toLowerCase().contains(q),
        )
        .toList();
  }

  List<Account> get accountsWithout2FA =>
      accounts.where((a) => !a.has2FA).toList();
}
