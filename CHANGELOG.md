# Changelog

## v0.1.0-alpha.3 — Personal ledger workflow
- Search and filter dated transactions, group by day, open category-specific records.
- Monthly calendar with daily income/expense, selected-day backfill and monthly totals.
- Monthly overall and per-category budgets, progress and overspending indicators.
- Dated transaction trends and category distribution, quick category chips and recent notes.
- SQLite v1 → v2 budget migration; portable workbook format v2 still imports v1.
- Debug test build only. Recurring transactions, notification reminders and app locking are planned.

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

## 0.1.1+4
- 步齐记账 / bookee；DDD 分层，轻量配色与主题。
- 分类自定义、图标编辑、数据迁移、四列网格；XLSX v3。
- 无 Worker 的公开发布源更新；仅 SHA-256 APK 校验、永久 Android 签名。
- 云备份独立配置，支持 Cloudflare 与系统云文件提供程序。
