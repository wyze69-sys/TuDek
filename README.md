# TuDek

Offline Password Vault & Built-In 2FA Authenticator built with Flutter.

## Key Features
- Store, search, edit, and delete account credentials offline.
- Generate strong 16-character passwords and check password strength.
- Built-in RFC 6238 TOTP 2FA generator per account with 30s countdown.
- Local security health audit (reuse, weak, missing 2FA, stale > 180 days).

## Project Structure
- `lib/model/` — `Account`, `TotpToken`, `Vault`, `SecurityAuditReport`
- `lib/service/` — `SecurityService`, `TotpService`
- `lib/data/` — `VaultRepository` (encrypted local storage + in-memory)
- `lib/screens/` — `home.dart`, `form.dart`, `detail.dart`, `health.dart`
- `lib/widgets/` — `widgets.dart`

## Run & Test
```bash
flutter pub get
flutter analyze
flutter test
```
