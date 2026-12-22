// FILE: vault.dart
// PURPOSE: Container holding all saved user accounts and providing lookup,
//   search, and 2FA-coverage queries for the HomeScreen and SecurityService.
// OOP ROLE / RELATIONSHIP: Aggregation (Vault ◇─ Account).
//   Vault collects a List<Account> objects together and is passed as a single
//   unit to SecurityService.auditVault(vault).
// HOW TO EXPLAIN: "Vault represents the user's password database in memory.
//   It uses aggregation to hold a list of Account objects and provides clean
//   helper methods for empty-state checks, ID lookup, search, and missing-2FA filtering."
import 'account.dart';

class Vault {
  // PART 1: Aggregated list of saved Account objects + const constructor
  final List<Account> accounts;

  const Vault({required this.accounts});

  // PART 2: Empty check used by UI (HomeScreen Empty state) and SecurityAuditReport
  // ("Not Assessed" when the vault has 0 accounts).
  bool get isEmpty => accounts.isEmpty;

  // PART 3: Looks up one specific Account by its unique ID
  // HOW: Loops through accounts sequentially; returns the matching Account,
  // or returns null (Account?) if no account has that ID.
  Account? findById(String id) {
    for (final account in accounts) {
      if (account.id == id) {
        return account;
      }
    }
    return null;
  }

  // PART 4: Case-insensitive search across both account title and username/email
  // EXAMPLE: search("CADT") or search("  cadt ") matches "CADT Portal" and "student@cadt.edu.kh".
  List<Account> search(String query) {
    // Normalize query by trimming spaces and converting to lowercase once.
    final keyword = query.trim().toLowerCase();
    // If search bar is blank, show all accounts without filtering.
    if (keyword.isEmpty) {
      return accounts;
    }

    // Collect every account whose title OR usernameOrEmail contains the keyword.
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

  // PART 5: Filters accounts that do NOT have 2FA enabled yet
  // WHY: Lets the UI or user quickly spot which accounts are still missing TotpToken.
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
