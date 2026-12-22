// FILE: vault_repository.dart
// PURPOSE: Offline vault persistence abstraction with in-memory test double and
//   authenticated local file storage (HMAC-SHA256 + SHA-256 CTR stream).

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../model/account.dart';
import '../model/totp.dart';
import '../model/vault.dart';

/// Persistence contract for loading and saving the user's offline [Vault].
abstract class VaultRepository {
  Future<Vault> loadVault();
  Future<void> saveVault(Vault vault);
}

/// Deterministic in-memory repository used for fast widget and unit tests.
class InMemoryVaultRepository implements VaultRepository {
  Vault _vault;

  InMemoryVaultRepository({Vault? initialVault})
    : _vault = initialVault ?? const Vault(accounts: []);

  @override
  Future<Vault> loadVault() async => _vault;

  @override
  Future<void> saveVault(Vault vault) async {
    _vault = Vault(accounts: List.unmodifiable(vault.accounts));
  }
}

/// Authenticated local file repository using SHA-256 counter-mode encryption
/// and HMAC-SHA256 integrity verification with `.bak` fallback recovery.
class EncryptedLocalVaultRepository implements VaultRepository {
  final Directory storageDir;
  final Uint8List _masterKey;

  EncryptedLocalVaultRepository({
    required this.storageDir,
    Uint8List? masterKey,
  }) : _masterKey = masterKey ?? _deriveDefaultKey();

  static Uint8List _deriveDefaultKey() {
    return Uint8List.fromList(
      sha256.convert(utf8.encode('tudek-local-vault-v1')).bytes,
    );
  }

  File get _primaryFile =>
      File('${storageDir.path}${Platform.pathSeparator}vault.enc.json');
  File get _backupFile =>
      File('${storageDir.path}${Platform.pathSeparator}vault.enc.json.bak');

  @override
  Future<Vault> loadVault() async {
    if (await _primaryFile.exists()) {
      try {
        return await _readEncryptedFile(_primaryFile);
      } catch (_) {
        if (await _backupFile.exists()) {
          return await _readEncryptedFile(_backupFile);
        }
        rethrow;
      }
    }
    if (await _backupFile.exists()) {
      return await _readEncryptedFile(_backupFile);
    }
    return const Vault(accounts: []);
  }

  @override
  Future<void> saveVault(Vault vault) async {
    if (!await storageDir.exists()) {
      await storageDir.create(recursive: true);
    }
    if (await _primaryFile.exists()) {
      try {
        await _readEncryptedFile(_primaryFile);
        await _primaryFile.copy(_backupFile.path);
      } catch (_) {
        // Never overwrite a valid .bak with a corrupted primary file.
      }
    }

    final payloadJson = jsonEncode({
      'version': 1,
      'accounts': vault.accounts.map(_accountToMap).toList(),
    });
    final envelope = _encryptEnvelope(utf8.encode(payloadJson));
    final tempFile = File('${_primaryFile.path}.tmp');
    await tempFile.writeAsString(jsonEncode(envelope), flush: true);
    await tempFile.rename(_primaryFile.path);
  }

  Future<Vault> _readEncryptedFile(File file) async {
    final raw = await file.readAsString();
    final envelope = jsonDecode(raw) as Map<String, dynamic>;
    final plaintextBytes = _decryptEnvelope(envelope);
    final decoded =
        jsonDecode(utf8.decode(plaintextBytes)) as Map<String, dynamic>;
    final rawAccounts = decoded['accounts'] as List<dynamic>? ?? const [];
    final accounts = rawAccounts
        .map((item) => _accountFromMap(item as Map<String, dynamic>))
        .toList();
    return Vault(accounts: List.unmodifiable(accounts));
  }

  Map<String, dynamic> _encryptEnvelope(List<int> plaintext) {
    final rng = Random.secure();
    final nonce = Uint8List.fromList(
      List.generate(16, (_) => rng.nextInt(256)),
    );
    final ciphertext = _xorKeystream(plaintext, nonce);
    final mac = _computeMac(nonce, ciphertext);
    return {
      'v': 1,
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(ciphertext),
      'mac': base64Encode(mac),
    };
  }

  List<int> _decryptEnvelope(Map<String, dynamic> envelope) {
    final nonce = base64Decode(envelope['nonce'] as String);
    final ciphertext = base64Decode(envelope['ciphertext'] as String);
    final expectedMac = base64Decode(envelope['mac'] as String);
    final actualMac = _computeMac(nonce, ciphertext);
    if (!_constantTimeEquals(expectedMac, actualMac)) {
      throw const FormatException('Vault integrity check failed.');
    }
    return _xorKeystream(ciphertext, nonce);
  }

  List<int> _xorKeystream(List<int> input, List<int> nonce) {
    final encKey = Hmac(sha256, _masterKey).convert(utf8.encode('enc')).bytes;
    final output = Uint8List(input.length);
    int offset = 0;
    int blockIndex = 0;
    while (offset < input.length) {
      final counterBytes = Uint8List(4)
        ..[0] = (blockIndex >> 24) & 0xFF
        ..[1] = (blockIndex >> 16) & 0xFF
        ..[2] = (blockIndex >> 8) & 0xFF
        ..[3] = blockIndex & 0xFF;
      final block = Hmac(
        sha256,
        encKey,
      ).convert([...nonce, ...counterBytes]).bytes;
      for (int i = 0; i < block.length && offset < input.length; i++, offset++) {
        output[offset] = input[offset] ^ block[i];
      }
      blockIndex++;
    }
    return output;
  }

  List<int> _computeMac(List<int> nonce, List<int> ciphertext) {
    final macKey = Hmac(sha256, _masterKey).convert(utf8.encode('mac')).bytes;
    return Hmac(sha256, macKey).convert([...nonce, ...ciphertext]).bytes;
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  Map<String, dynamic> _accountToMap(Account account) {
    final token = account.totpToken;
    return {
      'id': account.id,
      'title': account.title,
      'usernameOrEmail': account.usernameOrEmail,
      'password': account.password,
      'passwordUpdatedAt': account.passwordUpdatedAt.toIso8601String(),
      'totpToken': token == null
          ? null
          : {
              'issuer': token.issuer,
              'accountName': token.accountName,
              'secretKeyBase32': token.secretKeyBase32,
              'periodSeconds': token.periodSeconds,
              'digits': token.digits,
              'algorithm': token.algorithm.name,
            },
    };
  }

  Account _accountFromMap(Map<String, dynamic> map) {
    final rawToken = map['totpToken'] as Map<String, dynamic>?;
    return Account(
      id: map['id'] as String,
      title: map['title'] as String,
      usernameOrEmail: map['usernameOrEmail'] as String,
      password: map['password'] as String,
      passwordUpdatedAt: DateTime.parse(map['passwordUpdatedAt'] as String),
      totpToken: rawToken == null
          ? null
          : TotpToken(
              issuer: rawToken['issuer'] as String,
              accountName: rawToken['accountName'] as String,
              secretKeyBase32: rawToken['secretKeyBase32'] as String,
              periodSeconds: rawToken['periodSeconds'] as int? ?? 30,
              digits: rawToken['digits'] as int? ?? 6,
              algorithm: TotpAlgorithm.fromString(
                rawToken['algorithm'] as String? ?? 'SHA1',
              ),
            ),
    );
  }
}
