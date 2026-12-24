import 'package:flutter/material.dart';

import '../model/account.dart';
import '../model/audit.dart';
import '../service/security_service.dart';
import '../widgets/widgets.dart';

enum HomeState { loading, error, empty, ready }

class HomeScreen extends StatefulWidget {
  final List<Account> accounts;
  final SecurityAuditReport auditReport;
  final SecurityService securityService;
  final bool isLoading;
  final bool loadFailed;
  final String? statusBanner;
  final VoidCallback onDismissBanner;
  final VoidCallback onRetryLoad;
  final VoidCallback onAddAccount;
  final VoidCallback onOpenHealth;
  final ValueChanged<Account> onOpenAccount;

  const HomeScreen({
    super.key,
    required this.accounts,
    required this.auditReport,
    required this.securityService,
    required this.isLoading,
    required this.loadFailed,
    required this.statusBanner,
    required this.onDismissBanner,
    required this.onRetryLoad,
    required this.onAddAccount,
    required this.onOpenHealth,
    required this.onOpenAccount,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasAccounts = widget.accounts.isNotEmpty;
    final score = widget.auditReport.overallHealthScore;
    final issueCount = widget.auditReport.findings.length;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.header,
        foregroundColor: AppColors.ink,
        elevation: 0,
        title: Row(
          children: [
            const Text(
              'TuDek',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.dotActive,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            const Text(
              'OFFLINE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: AppColors.inkMuted,
              ),
            ),
          ],
        ),
        actions: hasAccounts && !widget.isLoading && !widget.loadFailed
            ? [
                Padding(
                  padding: const EdgeInsets.only(
                    right: 12,
                    top: 10,
                    bottom: 10,
                  ),
                  child: AppButton(
                    key: const Key('home_add_button'),
                    label: '+ Add',
                    height: 36,
                    onPressed: widget.onAddAccount,
                  ),
                ),
              ]
            : null,
      ),
      body: SafeArea(
        child: _buildBody(score: score, issueCount: issueCount),
      ),
    );
  }

  HomeState get _currentState {
    if (widget.isLoading) return HomeState.loading;
    if (widget.loadFailed) return HomeState.error;
    if (widget.accounts.isEmpty) return HomeState.empty;
    return HomeState.ready;
  }

  Widget _buildBody({required int? score, required int issueCount}) {
    switch (_currentState) {
      case HomeState.loading:
        return const Center(
          child: CircularProgressIndicator(color: AppColors.ink),
        );
      case HomeState.error:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Could not open the encrypted vault.',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                AppButton(label: 'Retry', onPressed: widget.onRetryLoad),
              ],
            ),
          ),
        );
      case HomeState.empty:
        return _buildEmptyState();
      case HomeState.ready:
        return _buildReadyState(score: score, issueCount: issueCount);
    }
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (widget.statusBanner != null) ...[
            StatusBanner(
              message: widget.statusBanner!,
              onDismiss: widget.onDismissBanner,
            ),
            const SizedBox(height: 12),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.ink, width: 1.3),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SECURITY AUDIT',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: AppColors.inkMuted,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Vault health: Not assessed',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Checks run once accounts are saved',
                  style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint,
                  border: Border.all(color: AppColors.borderLight, width: 1),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'No accounts',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Store passwords and 2FA offline',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      label: 'Add your first account',
                      fullWidth: true,
                      onPressed: widget.onAddAccount,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadyState({required int? score, required int issueCount}) {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.accounts
        : widget.accounts.where((account) {
            return account.title.toLowerCase().contains(query) ||
                account.usernameOrEmail.toLowerCase().contains(query);
          }).toList();

    final issueLabel = issueCount == 1 ? '1 issue' : '$issueCount issues';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        if (widget.statusBanner != null) ...[
          StatusBanner(
            message: widget.statusBanner!,
            onDismiss: widget.onDismissBanner,
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.ink, width: 1.4),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 38,
                height: 38,
                child: CircularProgressIndicator(
                  value: (score ?? 0) / 100.0,
                  strokeWidth: 4,
                  backgroundColor: AppColors.ringTrack,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vault health: ${score ?? 0}/100',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      issueLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppButton(
                key: const Key('home_view_issues_button'),
                label: 'View issues',
                isPrimary: false,
                height: 36,
                onPressed: widget.onOpenHealth,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('home_search_field'),
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Search by account or username...',
            prefixIcon: const Icon(Icons.search, color: AppColors.ink),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close, color: AppColors.ink),
                    onPressed: () => setState(() => _searchController.clear()),
                  ),
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        if (filtered.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'SAVED ACCOUNTS (${filtered.length})',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.inkMuted,
              ),
            ),
          ),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                const Text(
                  'No results',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'No accounts match "${_searchController.text.trim()}"',
                  style: const TextStyle(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Clear search',
                  onPressed: () => setState(() => _searchController.clear()),
                ),
              ],
            ),
          )
        else
          for (final account in filtered) ...[
            AccountTile(
              title: account.title,
              usernameOrEmail: account.usernameOrEmail,
              isWeak:
                  widget.securityService
                      .estimatePasswordStrength(account.password)
                      .score <
                  SecurityService.weakScoreThreshold,
              hasAuthenticator: account.has2FA,
              onTap: () => widget.onOpenAccount(account),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}
