# Changelog

## v0.1.0-alpha.2 — Android build compatibility
- Replace the incompatible Android file picker with Flutter's maintained file_selector plugin for Excel import, and pin the CI Flutter version to the known test toolchain.
- Publish an explicitly marked debug-signed Android test APK and checksums only after CI passes. Production signing remains a separate step.

## v0.1.0-alpha.1 — Development baseline
- Offline income/expense CRUD and period/category statistics.
- Excel export/import with confirmed full restore, optional manually triggered private R2 backup.
- Browser QA preview uses only mock data and the same Flutter UI.
- Private GitHub release update protocol and Android installer handoff.
- CI for static analysis, unit tests, worker tests, browser build and Android APK.
- Source baseline: Flutter/Android build and actual device update still require CI/device verification.
