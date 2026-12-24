import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/vault_repository.dart';
import 'model/account.dart';
import 'model/audit.dart';
import 'model/totp.dart';
import 'model/vault.dart';
import 'screens/detail.dart';
import 'screens/form.dart';
import 'screens/health.dart';
import 'screens/home.dart';
import 'service/security_service.dart';
import 'service/totp_service.dart';
import 'widgets/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TuDekApp());
}

class TuDekApp extends StatefulWidget {
  final VaultRepository? repository;
  final DateTime? fixedTimestamp;

  const TuDekApp({super.key, this.repository, this.fixedTimestamp});

  @override
  State<TuDekApp> createState() => _TuDekAppState();
}

class _TuDekAppState extends State<TuDekApp> {
  static const SecurityService _securityService = SecurityService();
  static const TotpService _totpService = TotpService();

  final _navigatorKey = GlobalKey<NavigatorState>();
  final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  late final VaultRepository _repository;
  Vault _vault = const Vault(accounts: []);
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _isSaving = false;
  String? _homeBanner;

  late DateTime _currentTimestamp;
  Timer? _wallClockTimer;
  Timer? _clipboardScrubTimer;
  String? _copiedValue;

  @override
  void initState() {
    super.initState();
    _currentTimestamp = widget.fixedTimestamp ?? DateTime.now().toUtc();
    _repository =
        widget.repository ??
        (kIsWeb
            ? InMemoryVaultRepository()
            : EncryptedLocalVaultRepository(
                storageDir: Directory(
                  '${Directory.systemTemp.path}${Platform.pathSeparator}tudek_vault',
                ),
              ));
    _loadVault();

    if (widget.fixedTimestamp == null) {
      _wallClockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        _currentTimestamp = DateTime.now().toUtc();
        _revision.value++;
      });
    }
  }

  @override
  void dispose() {
    _wallClockTimer?.cancel();
    _clipboardScrubTimer?.cancel();
    _revision.dispose();
    super.dispose();
  }

  DateTime _now() => widget.fixedTimestamp ?? _currentTimestamp;

  Future<void> _loadVault() async {
    if (!_isLoading) setState(() => _isLoading = true);
    try {
      final loaded = await _repository.loadVault();
      if (!mounted) return;
      setState(() {
        _vault = loaded;
        _isLoading = false;
        _loadFailed = false;
      });
      _revision.value++;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  Future<bool> _persistAccounts(List<Account> accounts) async {
    if (_isLoading || _loadFailed || _isSaving) return false;
    final nextVault = Vault(accounts: List.unmodifiable(accounts));
    setState(() => _isSaving = true);
    try {
      await _repository.saveVault(nextVault);
      if (!mounted) return false;
      setState(() => _vault = nextVault);
      _revision.value++;
      return true;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _saveAccount(Account account, {required bool isNew}) {
    final next = [..._vault.accounts];
    final index = next.indexWhere((a) => a.id == account.id);
    if (index >= 0) {
      next[index] = account;
    } else if (isNew) {
      next.insert(0, account);
    } else {
      next.add(account);
    }
    return _persistAccounts(next);
  }

  Future<bool> _attachAuthenticator(String accountId, TotpToken token) {
    final next = _vault.accounts.map((account) {
      if (account.id != accountId) return account;
      return Account(
        id: account.id,
        title: account.title,
        usernameOrEmail: account.usernameOrEmail,
        password: account.password,
        totpToken: token,
        passwordUpdatedAt: account.passwordUpdatedAt,
      );
    }).toList();
    return _persistAccounts(next);
  }

  Future<bool> _removeAuthenticator(String accountId) {
    final next = _vault.accounts.map((account) {
      if (account.id != accountId) return account;
      return Account(
        id: account.id,
        title: account.title,
        usernameOrEmail: account.usernameOrEmail,
        password: account.password,
        passwordUpdatedAt: account.passwordUpdatedAt,
      );
    }).toList();
    return _persistAccounts(next);
  }

  Future<bool> _deleteAccount(String accountId) {
    final next = _vault.accounts.where((a) => a.id != accountId).toList();
    return _persistAccounts(next);
  }

  void _copySensitive(String value) {
    _copiedValue = value;
    Clipboard.setData(ClipboardData(text: value));
    _clipboardScrubTimer?.cancel();
    _clipboardScrubTimer = Timer(const Duration(seconds: 30), () async {
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current?.text == _copiedValue) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  Account? _findAccountByTitle(String title) {
    for (final account in _vault.accounts) {
      if (account.title == title) return account;
    }
    return null;
  }

  SecurityAuditReport get _currentAuditReport =>
      _securityService.auditVault(_vault, now: _now());

  Future<void> _openAddAccount() async {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    final created = await nav.push<Account>(
      MaterialPageRoute(
        builder: (_) => AccountFormScreen(
          securityService: _securityService,
          nowProvider: _now,
          onSave: _saveAccount,
          onCopySensitive: _copySensitive,
        ),
      ),
    );
    if (created == null || !mounted) return;
    await _openAccountDetail(
      created.id,
      initialBanner: 'Account saved — 2FA optional below',
    );
  }

  Future<void> _openHealth() async {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    await nav.push<void>(
      MaterialPageRoute(
        builder: (_) => HealthScreen(
          revision: _revision,
          getAuditReport: () => _currentAuditReport,
          getAccountByTitle: _findAccountByTitle,
          securityService: _securityService,
          totpService: _totpService,
          nowProvider: _now,
          onSaveAccount: _saveAccount,
          onAttachAuthenticator: _attachAuthenticator,
          onCopySensitive: _copySensitive,
        ),
      ),
    );
  }

  Future<void> _openAccountDetail(
    String accountId, {
    String? initialBanner,
  }) async {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    final banner = await nav.push<String>(
      MaterialPageRoute(
        builder: (_) => AccountDetailScreen(
          accountId: accountId,
          revision: _revision,
          getAccount: (id) => _vault.findById(id),
          getTotalAccountCount: () => _vault.accounts.length,
          nowProvider: _now,
          totpService: _totpService,
          initialBanner: initialBanner,
          onCopySensitive: _copySensitive,
          onEditAccount: (account) async {
            final updated = await nav.push<Account>(
              MaterialPageRoute(
                builder: (_) => AccountFormScreen(
                  initialAccount: account,
                  securityService: _securityService,
                  nowProvider: _now,
                  onSave: _saveAccount,
                  onCopySensitive: _copySensitive,
                ),
              ),
            );
            return updated != null;
          },
          onAttachAuthenticator: _attachAuthenticator,
          onRemoveAuthenticator: _removeAuthenticator,
          onDeleteAccount: _deleteAccount,
        ),
      ),
    );
    if (banner != null && mounted) {
      setState(() => _homeBanner = banner);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TuDek',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: const ColorScheme.light(
          primary: AppColors.primary,
          onPrimary: Colors.white,
          surface: AppColors.surface,
          onSurface: AppColors.ink,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.header,
          foregroundColor: AppColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          shape: Border(
            bottom: BorderSide(color: AppColors.borderLight, width: 1),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: AppColors.surfaceTint,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: AppColors.borderLight, width: 1),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: AppColors.borderLight, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: AppColors.ink, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: AppColors.dotAlert, width: 1.2),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.zero,
            borderSide: BorderSide(color: AppColors.dotAlert, width: 1.5),
          ),
        ),
      ),
      home: HomeScreen(
        accounts: _vault.accounts,
        auditReport: _currentAuditReport,
        securityService: _securityService,
        isLoading: _isLoading,
        loadFailed: _loadFailed,
        statusBanner: _homeBanner,
        onDismissBanner: () => setState(() => _homeBanner = null),
        onRetryLoad: _loadVault,
        onAddAccount: _openAddAccount,
        onOpenHealth: _openHealth,
        onOpenAccount: (account) => _openAccountDetail(account.id),
      ),
    );
  }
}
