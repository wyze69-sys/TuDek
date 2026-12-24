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

    if (keyword.isEmpty) {
      return accounts;
    }

    final matches = <Account>[];
    for (final account in accounts) {
      final inTitle = account.title.toLowerCase().contains(keyword);
      final inUser = account.usernameOrEmail.toLowerCase().contains(keyword);
      if (inTitle || inUser) {
        matches.add(account);
      }
    }
    return matches;
  }

  List<Account> get accountsWithout2FA {
    final result = <Account>[];
    for (final account in accounts) {
      if (!account.has2FA) {
        result.add(account);
      }
    }
    return result;
  }
}
