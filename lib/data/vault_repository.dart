import '../model/vault.dart';

abstract class VaultRepository {
  Vault load();
  Future<void> save(Vault vault);
}

class InMemoryVaultRepository implements VaultRepository {
  Vault _vault;

  InMemoryVaultRepository({Vault? initialVault})
    : _vault = initialVault ?? const Vault(accounts: []);

  @override
  Vault load() => _vault;

  @override
  Future<void> save(Vault vault) async {
    _vault = vault;
  }
}
