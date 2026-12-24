import 'account.dart';

class Vault {
  final List<Account> accounts;

  const Vault({required this.accounts});

  bool get isEmpty => accounts.isEmpty;

  Account? findById(String id) {
    for (final account in accounts) {
      if (account.id == id) {
        return account;
      }
    }
    return null;
  }

  List<Account> search(String query) {
    final keyword = query.trim().toLowerCase();
    if (keyword.isEmpty) return accounts;
    return accounts
        .where(
          (account) =>
              account.title.toLowerCase().contains(keyword) ||
              account.usernameOrEmail.toLowerCase().contains(keyword),
        )
        .toList();
  }

  List<Account> get accountsWithout2FA =>
      accounts.where((account) => !account.has2FA).toList();
}
