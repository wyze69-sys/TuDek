import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/data/vault_repository.dart';
import 'package:tudek/main.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/model/vault.dart';
import 'package:tudek/screens/detail.dart';
import 'package:tudek/screens/form.dart';
import 'package:tudek/screens/health.dart';
import 'package:tudek/service/security_service.dart';
import 'package:tudek/service/totp_service.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 3, 1, 12, 0, 28);

  testWidgets('HomeScreen renders empty vault state', (tester) async {
    await tester.pumpWidget(
      TuDekApp(repository: InMemoryVaultRepository(), fixedTimestamp: fixedNow),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vault health: Not assessed'), findsOneWidget);
    expect(find.text('No accounts'), findsOneWidget);
    expect(find.text('Add your first account'), findsOneWidget);
  });

  testWidgets('HomeScreen renders populated vault and filters search', (
    tester,
  ) async {
    final repo = InMemoryVaultRepository(
      initialVault: Vault(
        accounts: [
          Account(
            id: 'acc_1',
            title: 'CADT Student Portal',
            usernameOrEmail: 'student@cadt.edu.kh',
            password: 'vK9#mP2\$xL8!qR4@',
            passwordUpdatedAt: fixedNow,
          ),
          Account(
            id: 'acc_2',
            title: 'Campus Wi-Fi',
            usernameOrEmail: 'student.wifi',
            password: 'password',
            passwordUpdatedAt: fixedNow,
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      TuDekApp(repository: repo, fixedTimestamp: fixedNow),
    );
    await tester.pumpAndSettle();

    expect(find.text('CADT Student Portal'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('home_search_field')),
      'Library',
    );
    await tester.pump();
    expect(find.text('No results'), findsOneWidget);
  });

  testWidgets('AccountFormScreen validates empty fields and preserves inputs', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountFormScreen(
          securityService: const SecurityService(),
          nowProvider: () => fixedNow,
          onSave: (_, {required isNew}) async => true,
          onCopySensitive: (_) {},
        ),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('form_username_field')),
      'student@cadt.edu.kh',
    );
    await tester.tap(find.byKey(const Key('form_generate_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('form_save_button')));
    await tester.pump();

    expect(find.text('Enter an account name'), findsOneWidget);
    expect(find.text('student@cadt.edu.kh'), findsOneWidget);
    expect(find.textContaining('Password strength:'), findsOneWidget);
  });

  testWidgets(
    'AccountDetailScreen displays live TOTP code and validates 2FA key',
    (tester) async {
      final account = Account(
        id: 'acc_1',
        title: 'CADT Student Portal',
        usernameOrEmail: 'student@cadt.edu.kh',
        password: 'vK9#mP2\$xL8!qR4@',
        passwordUpdatedAt: fixedNow,
        totpToken: TotpToken(
          issuer: 'CADT Student Portal',
          accountName: 'student@cadt.edu.kh',
          secretKeyBase32: 'JBSWY3DPEHPK3PXP',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AccountDetailScreen(
            accountId: account.id,
            revision: ValueNotifier<int>(0),
            getAccount: (_) => account,
            getTotalAccountCount: () => 1,
            nowProvider: () => fixedNow,
            totpService: const TotpService(),
            onCopySensitive: (_) {},
            onEditAccount: (_) async => false,
            onAttachAuthenticator: (_, _) async => true,
            onRemoveAuthenticator: (_) async => true,
            onDeleteAccount: (_) async => true,
          ),
        ),
      );

      expect(find.text('! Expiring in 2s'), findsOneWidget);
      expect(find.byKey(const Key('detail_copy_code_button')), findsOneWidget);
    },
  );

  testWidgets('HealthScreen renders score and sorted findings', (tester) async {
    const securityService = SecurityService();
    final vault = Vault(
      accounts: [
        Account(
          id: 'acc_1',
          title: 'Campus Wi-Fi',
          usernameOrEmail: 'student.wifi',
          password: 'password',
          passwordUpdatedAt: fixedNow,
        ),
      ],
    );
    final report = securityService.auditVault(vault, now: fixedNow);

    await tester.pumpWidget(
      MaterialApp(
        home: HealthScreen(
          revision: ValueNotifier<int>(0),
          getAuditReport: () => report,
          getAccountById: (_) => vault.accounts.first,
          securityService: securityService,
          totpService: const TotpService(),
          nowProvider: () => fixedNow,
          onSaveAccount: (_, {required isNew}) async => true,
          onAttachAuthenticator: (_, _) async => true,
          onCopySensitive: (_) {},
        ),
      ),
    );

    expect(find.text('77/100'), findsOneWidget);
    expect(find.text('Update saved password'), findsOneWidget);
    expect(find.text('Set up 2FA'), findsOneWidget);
  });

  testWidgets('AccountFormScreen shows Edit account title when editing', (
    tester,
  ) async {
    final existing = Account(
      id: 'acc_edit',
      title: 'CADT Portal',
      usernameOrEmail: 'student@cadt.edu.kh',
      password: 'vK9#mP2\$xL8!qR4@',
      passwordUpdatedAt: fixedNow,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AccountFormScreen(
          initialAccount: existing,
          securityService: const SecurityService(),
          nowProvider: () => fixedNow,
          onSave: (_, {required isNew}) async => true,
          onCopySensitive: (_) {},
        ),
      ),
    );

    expect(find.text('Edit account'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('AccountDetailScreen toggles password visibility', (
    tester,
  ) async {
    final account = Account(
      id: 'acc_vis',
      title: 'Campus Wi-Fi',
      usernameOrEmail: 'student.wifi',
      password: 'MySecretPassword!1',
      passwordUpdatedAt: fixedNow,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AccountDetailScreen(
          accountId: account.id,
          revision: ValueNotifier<int>(0),
          getAccount: (_) => account,
          getTotalAccountCount: () => 1,
          nowProvider: () => fixedNow,
          totpService: const TotpService(),
          onCopySensitive: (_) {},
          onEditAccount: (_) async => false,
          onAttachAuthenticator: (_, _) async => true,
          onRemoveAuthenticator: (_) async => true,
          onDeleteAccount: (_) async => true,
        ),
      ),
    );

    expect(find.text('MySecretPassword!1'), findsNothing);
    await tester.tap(find.byKey(const Key('detail_toggle_password_button')));
    await tester.pump();
    expect(find.text('MySecretPassword!1'), findsOneWidget);
  });

  testWidgets('HealthScreen shows Not assessed when vault is empty', (
    tester,
  ) async {
    const securityService = SecurityService();
    final report = securityService.auditVault(
      const Vault(accounts: []),
      now: fixedNow,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HealthScreen(
          revision: ValueNotifier<int>(0),
          getAuditReport: () => report,
          getAccountById: (_) => null,
          securityService: securityService,
          totpService: const TotpService(),
          nowProvider: () => fixedNow,
          onSaveAccount: (_, {required isNew}) async => true,
          onAttachAuthenticator: (_, _) async => true,
          onCopySensitive: (_) {},
        ),
      ),
    );

    expect(find.text('Not assessed'), findsWidgets);
  });

  testWidgets('AccountFormScreen shows error when save fails', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AccountFormScreen(
          securityService: const SecurityService(),
          nowProvider: () => fixedNow,
          onSave: (_, {required isNew}) async => false,
          onCopySensitive: (_) {},
        ),
      ),
    );

    await tester.enterText(
      find.byKey(const Key('form_account_name_field')),
      'GitHub',
    );
    await tester.enterText(
      find.byKey(const Key('form_username_field')),
      'student@cadt.edu.kh',
    );
    await tester.enterText(
      find.byKey(const Key('form_password_field')),
      'vK9#mP2\$xL8!qR4@',
    );
    await tester.tap(find.byKey(const Key('form_save_button')));
    await tester.pump();

    expect(
      find.text('Could not save account. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('GitHub'), findsOneWidget);
    expect(find.text('student@cadt.edu.kh'), findsOneWidget);
  });

  testWidgets('HealthScreen resolves duplicate account titles by ID', (
    tester,
  ) async {
    const securityService = SecurityService();
    final first = Account(
      id: 'acc_a',
      title: 'Gmail',
      usernameOrEmail: 'first@cadt.edu.kh',
      password: 'vK9#mP2\$xL8!qR4@',
      passwordUpdatedAt: fixedNow,
      totpToken: TotpToken(
        issuer: 'Gmail',
        accountName: 'first@cadt.edu.kh',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
      ),
    );
    final second = Account(
      id: 'acc_b',
      title: 'Gmail',
      usernameOrEmail: 'second@cadt.edu.kh',
      password: 'password',
      passwordUpdatedAt: fixedNow,
      totpToken: TotpToken(
        issuer: 'Gmail',
        accountName: 'second@cadt.edu.kh',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
      ),
    );
    final vault = Vault(accounts: [first, second]);
    final report = securityService.auditVault(vault, now: fixedNow);
    expect(report.findings.single.affectedAccountIds, ['acc_b']);

    String? requestedId;
    await tester.pumpWidget(
      MaterialApp(
        home: HealthScreen(
          revision: ValueNotifier<int>(0),
          getAuditReport: () => report,
          getAccountById: (id) {
            requestedId = id;
            return vault.findById(id);
          },
          securityService: securityService,
          totpService: const TotpService(),
          nowProvider: () => fixedNow,
          onSaveAccount: (_, {required isNew}) async => true,
          onAttachAuthenticator: (_, _) async => true,
          onCopySensitive: (_) {},
        ),
      ),
    );

    await tester.tap(find.text('Update saved password'));
    await tester.pumpAndSettle();

    expect(requestedId, 'acc_b');
    expect(find.text('second@cadt.edu.kh'), findsOneWidget);
  });
}
