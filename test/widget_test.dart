import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/data/vault_repository.dart';
import 'package:tudek/main.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/model/vault.dart';
import 'package:tudek/screens/account_detail_screen.dart';
import 'package:tudek/screens/account_form_screen.dart';
import 'package:tudek/screens/setup_2fa_modal.dart';
import 'package:tudek/screens/vault_health_screen.dart';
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

  testWidgets('HomeScreen renders populated vault accounts', (tester) async {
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
        ],
      ),
    );
    await tester.pumpWidget(
      TuDekApp(repository: repo, fixedTimestamp: fixedNow),
    );
    await tester.pumpAndSettle();

    expect(find.text('CADT Student Portal'), findsOneWidget);
    expect(find.text('student@cadt.edu.kh'), findsOneWidget);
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

    expect(find.text('! Enter an account name'), findsOneWidget);
    expect(find.text('student@cadt.edu.kh'), findsOneWidget);
    expect(find.textContaining('Password strength:'), findsOneWidget);
  });

  testWidgets('Setup2FAModal handles camera denied and manual key error', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Setup2FAModal(
          accountTitle: 'CADT Student Portal',
          accountUsername: 'student@cadt.edu.kh',
          totpService: TotpService(),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('setup_2fa_simulate_denied_button')));
    await tester.pumpAndSettle();
    expect(find.text('Camera access denied'), findsOneWidget);

    await tester.tap(find.byKey(const Key('setup_2fa_enter_manual_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('setup_key_field')),
      'INVALID01',
    );
    await tester.pump();

    expect(
      find.textContaining(
        'Invalid setup key. Use letters A-Z and numbers 2-7 only',
      ),
      findsOneWidget,
    );
  });

  testWidgets('AccountDetailScreen displays live TOTP code and countdown', (
    tester,
  ) async {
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
  });

  testWidgets('VaultHealthScreen renders score and sorted findings', (
    tester,
  ) async {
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
        home: VaultHealthScreen(
          revision: ValueNotifier<int>(0),
          getAuditReport: () => report,
          getAccountByTitle: (_) => vault.accounts.first,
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
}
