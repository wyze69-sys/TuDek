# TuDek — Project Handoff

## 1. Current Status
- **Branch / HEAD:** `main @ 8aec754` plus pending model/demo alignment commit (43 total commits after push: `wyze69-sys`: 23, `THAL SOTHARITH`: 20).
- **Local Working Tree:** Synced `HealthScreen` with `SecurityAuditReport.ratingLabel` and `AuditFinding.summary`, wired `Vault.accountsWithout2FA` directly in `SecurityService.auditVault`, and stacked `_Setup2FADialog` buttons vertically so `Add authenticator` never truncates on 390px screens.
- **Health:** `flutter analyze` (0 issues) and `flutter test` (27/27 passing).
- **Last Completed Milestone:** M4 Final Jury preparation — monochrome Swiss/editorial UI, 1-to-1 model/demo sync, and Muse AI slide pack in `C:\Users\User\Downloads\TuDek_MuseAI_Slide_Pack.zip`.

## 2. What's Done
- **Offline Models (`lib/model/`):** `Account`, `TotpToken` (with Base32 normalization), `Vault` (search/lookup), `SecurityAuditReport` & `AuditFinding`.
- **Services (`lib/service/`):** `SecurityService` (CSPRNG password generator, strength estimation, vault audit scoring/penalties) and `TotpService` (RFC 6238 HMAC-SHA1/256/512 TOTP, countdown, `otpauth://totp/` URI parser).
- **Storage (`lib/data/vault_repository.dart`):** `InMemoryVaultRepository` (used on web) and `EncryptedLocalVaultRepository` (HMAC-authenticated XOR keystream envelope with atomic `.tmp` write and `.bak` corruption recovery).
- **Screens (`lib/screens/`):** 4 focused screens — `home.dart` (`HomeState` enum), `form.dart` (Add/Edit + inline validation + generator), `detail.dart` (credentials, 30s clipboard scrub, live TOTP, manual Base32 + sample QR dialog, safe delete/remove dialogs), and `health.dart` (severity-sorted findings with direct fix flows).
- **Styling (`lib/widgets/widgets.dart`, `lib/main.dart`):** Monochrome Swiss/editorial theme (`#FFFFFF` canvas, `#111111` ink, `0px` corners, `1px` hairlines, restrained green/red status dots).
- **Tests (`test/`):** 25 tests across `test/model/` (4), `test/service/` (8), `test/data/` (5), and `test/widget_test.dart` (8).

## 3. How to Run & Verify
```bash
cd D:\PROJECT\v1andv2\TuDek
flutter pub get
flutter analyze
flutter test
flutter run
```

## 4. Architecture & Key Decisions
- **State flow:** `TuDekApp` in `lib/main.dart` owns `_vault` state, persistence, 1-second `_revision` ticker, and 30-second clipboard auto-clear; screens receive data and callbacks.
- **No camera plugin:** Live camera QR scanning was intentionally simplified to manual Base32 entry + `Use sample QR code` (`otpauth://totp/` parsing) so the app runs cleanly across mobile, desktop, and web without hardware plugins.
- **Web vs non-web storage:** `kIsWeb` selects `InMemoryVaultRepository`; native platforms use `EncryptedLocalVaultRepository` inside the temp directory `tudek_vault`.
- **Empty vault invariant:** `SecurityAuditReport.overallHealthScore` is `null` (`Not assessed`) when `totalAccountsAnalyzed == 0`, never a fake `100/100`.
- **UI theme inheritance:** `AppBar` and `TextField` styling are centralized in `ThemeData` in `lib/main.dart` so individual screens stay minimal.

## 5. Next Steps / Open Issues
- Review and commit the pending code simplification diff and `HANDOFF.md` if satisfied.
- Update Slide 13 commit count in `TuDek_M4_Defence_Slides_Custom.html`/`.pdf` from `19` to `20` (and refresh embedded phone screenshots if presenting the new monochrome UI).
- Future enhancements (out of M4 scope): live hardware camera QR scanning, master PIN/biometric vault lock, and persistent app-documents storage directory instead of `Directory.systemTemp`.
