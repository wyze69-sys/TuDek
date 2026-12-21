import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/vault_repository.dart';
import 'model/account.dart';
import 'model/totp.dart';
import 'model/vault.dart';
import 'screens/account_detail_screen.dart';
import 'screens/account_form_screen.dart';
import 'service/security_service.dart';
import 'service/totp_service.dart';
import 'widgets/tudek_widgets.dart';

void main() {
  runApp(TuDekApp(repository: InMemoryVaultRepository()));
}

class TuDekApp extends StatefulWidget {
  final VaultRepository repository;
  final DateTime? fixedTimestamp;

  const TuDekApp({super.key, required this.repository, this.fixedTimestamp});

  @override
  State<TuDekApp> createState() => _TuDekAppState();
}

class _TuDekAppState extends State<TuDekApp> {
  late Vault _vault;
  late final ValueNotifier<int> _revision;
  final SecurityService _securityService = const SecurityService();
  final TotpService _totpService = const TotpService();

  @override
  void initState() {
    super.initState();
    _vault = widget.repository.load();
    _revision = ValueNotifier<int>(0);
  }

  @override
  void dispose() {
    _revision.dispose();
    super.dispose();
  }

  DateTime _now() => widget.fixedTimestamp ?? DateTime.now();

  Future<void> _saveVault() async {
    await widget.repository.save(_vault);
    _revision.value++;
  }

  Future<bool> _onSaveAccount(Account account, {required bool isNew}) async {
    final accounts = _vault.accounts.map((item) => item).toList();
    if (isNew) {
      accounts.add(account);
    } else {
      final index = accounts.indexWhere((item) => item.id == account.id);
      if (index >= 0) {
        accounts[index] = account;
      } else {
        accounts.add(account);
      }
    }
    setState(() => _vault = Vault(accounts: accounts));
    await _saveVault();
    return true;
  }

  void _openAddAccount(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountFormScreen(
          securityService: _securityService,
          nowProvider: _now,
          onSave: _onSaveAccount,
          onCopySensitive: _copySensitive,
        ),
      ),
    );
  }

  void _openEditAccount(BuildContext context, Account account) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountFormScreen(
          initialAccount: account,
          securityService: _securityService,
          nowProvider: _now,
          onSave: _onSaveAccount,
          onCopySensitive: _copySensitive,
        ),
      ),
    );
  }

  void _copySensitive(String value) {
    Clipboard.setData(ClipboardData(text: value));
  }

  Future<bool> _attachAuthenticator(
    String accountId,
    TotpToken totpToken,
  ) async {
    final accounts = _vault.accounts.map((account) {
      if (account.id != accountId) return account;
      return Account(
        id: account.id,
        title: account.title,
        usernameOrEmail: account.usernameOrEmail,
        password: account.password,
        totpToken: totpToken,
        passwordUpdatedAt: account.passwordUpdatedAt,
      );
    }).toList();
    setState(() => _vault = Vault(accounts: accounts));
    await _saveVault();
    return true;
  }

  Future<bool> _removeAuthenticator(String accountId) async {
    final accounts = _vault.accounts.map((account) {
      if (account.id != accountId) return account;
      return Account(
        id: account.id,
        title: account.title,
        usernameOrEmail: account.usernameOrEmail,
        password: account.password,
        passwordUpdatedAt: account.passwordUpdatedAt,
      );
    }).toList();
    setState(() => _vault = Vault(accounts: accounts));
    await _saveVault();
    return true;
  }

  Future<bool> _deleteAccount(String accountId) async {
    final accounts = _vault.accounts
        .where((account) => account.id != accountId)
        .toList();
    setState(() => _vault = Vault(accounts: accounts));
    await _saveVault();
    return true;
  }

  void _openDetail(BuildContext context, Account account) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AccountDetailScreen(
          accountId: account.id,
          revision: _revision,
          getAccount: (id) => _vault.findById(id),
          getTotalAccountCount: () => _vault.accounts.length,
          nowProvider: _now,
          totpService: _totpService,
          onCopySensitive: _copySensitive,
          onEditAccount: (updated) async {
            _openEditAccount(context, updated);
            return false;
          },
          onAttachAuthenticator: _attachAuthenticator,
          onRemoveAuthenticator: _removeAuthenticator,
          onDeleteAccount: _deleteAccount,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: V3Palette.bg,
        colorScheme: ColorScheme.fromSeed(seedColor: V3Palette.ink),
      ),
      home: HomeScreen(
        vault: _vault,
        revision: _revision,
        securityService: _securityService,
        nowProvider: _now,
        onAddAccount: _openAddAccount,
        onOpenAccount: _openDetail,
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final Vault vault;
  final Listenable revision;
  final SecurityService securityService;
  final DateTime Function() nowProvider;
  final void Function(BuildContext context) onAddAccount;
  final void Function(BuildContext context, Account account) onOpenAccount;

  const HomeScreen({
    super.key,
    required this.vault,
    required this.revision,
    required this.securityService,
    required this.nowProvider,
    required this.onAddAccount,
    required this.onOpenAccount,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.revision,
      builder: (context, _) {
        final accounts = widget.vault.search(_search);
        return Scaffold(
          backgroundColor: V3Palette.bg,
          appBar: AppBar(
            backgroundColor: V3Palette.header,
            title: const Text('TuDek'),
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Vault health: Not assessed',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search accounts',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _search = value),
                ),
                const SizedBox(height: 12),
                if (accounts.isEmpty)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('No accounts'),
                          const SizedBox(height: 10),
                          AppButton(
                            label: 'Add your first account',
                            onPressed: () => widget.onAddAccount(context),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: accounts.length,
                      itemBuilder: (context, index) {
                        final account = accounts[index];
                        return Card(
                          child: ListTile(
                            title: Text(account.title),
                            subtitle: Text(account.usernameOrEmail),
                            onTap: () => widget.onOpenAccount(context, account),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
