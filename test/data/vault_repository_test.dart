import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/data/vault_repository.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/model/vault.dart';

void main() {
  final fixedNow = DateTime.utc(2026, 3, 1, 12, 0, 0);

  test('InMemoryVaultRepository loads empty vault and saves updates', () async {
    final repo = InMemoryVaultRepository();
    expect((await repo.loadVault()).isEmpty, isTrue);

    final vault = Vault(
      accounts: [
        Account(
          id: 'acc_1',
          title: 'CADT Portal',
          usernameOrEmail: 'student@cadt.edu.kh',
          password: 'vK9#mP2\$xL8!qR4@',
          passwordUpdatedAt: fixedNow,
        ),
      ],
    );
    await repo.saveVault(vault);
    final loaded = await repo.loadVault();
    expect(loaded.accounts.length, 1);
    expect(loaded.accounts.first.title, 'CADT Portal');
  });

  test(
    'EncryptedLocalVaultRepository roundtrips vault without plaintext leakage',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'tudek_vault_test_',
      );
      addTearDown(() => tempDir.delete(recursive: true));

      final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
      final repo = EncryptedLocalVaultRepository(
        storageDir: tempDir,
        masterKey: key,
      );

      final vault = Vault(
        accounts: [
          Account(
            id: 'acc_portal',
            title: 'CADT Student Portal',
            usernameOrEmail: 'student@cadt.edu.kh',
            password: 'SuperSecret!Password99',
            passwordUpdatedAt: fixedNow,
            totpToken: TotpToken(
              issuer: 'CADT',
              accountName: 'student@cadt.edu.kh',
              secretKeyBase32: 'JBSWY3DPEHPK3PXP',
            ),
          ),
        ],
      );

      await repo.saveVault(vault);
      final rawDisk = await File(
        '${tempDir.path}${Platform.pathSeparator}vault.enc.json',
      ).readAsString();
      expect(rawDisk.contains('SuperSecret!Password99'), isFalse);
      expect(rawDisk.contains('JBSWY3DPEHPK3PXP'), isFalse);

      final loaded = await repo.loadVault();
      expect(loaded.accounts.length, 1);
      expect(loaded.accounts.first.title, 'CADT Student Portal');
      expect(
        loaded.accounts.first.totpToken?.secretKeyBase32,
        'JBSWY3DPEHPK3PXP',
      );
    },
  );

  test(
    'EncryptedLocalVaultRepository detects tampering and falls back to .bak',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('tudek_bak_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final key = Uint8List.fromList(List<int>.generate(32, (i) => 255 - i));
      final repo = EncryptedLocalVaultRepository(
        storageDir: tempDir,
        masterKey: key,
      );

      final v1 = Vault(
        accounts: [
          Account(
            id: 'acc_1',
            title: 'Account One',
            usernameOrEmail: 'one@cadt.edu.kh',
            password: 'Password#One123',
            passwordUpdatedAt: fixedNow,
          ),
        ],
      );
      final v2 = Vault(
        accounts: [
          Account(
            id: 'acc_2',
            title: 'Account Two',
            usernameOrEmail: 'two@cadt.edu.kh',
            password: 'Password#Two123',
            passwordUpdatedAt: fixedNow,
          ),
        ],
      );

      await repo.saveVault(v1);
      await repo.saveVault(v2);

      final primary = File(
        '${tempDir.path}${Platform.pathSeparator}vault.enc.json',
      );
      await primary.writeAsString(
        '{"v":1,"nonce":"AAAA","ciphertext":"BBBB","mac":"CCCC"}',
      );

      final recovered = await repo.loadVault();
      expect(recovered.accounts.single.title, 'Account One');
    },
  );

  test(
    'EncryptedLocalVaultRepository returns empty vault on fresh directory',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'tudek_empty_test_',
      );
      addTearDown(() => tempDir.delete(recursive: true));

      final repo = EncryptedLocalVaultRepository(storageDir: tempDir);
      final vault = await repo.loadVault();
      expect(vault.isEmpty, isTrue);
    },
  );
}
