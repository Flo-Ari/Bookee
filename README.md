# bookee · 步齐记账
Android-first Flutter / SQLite offline ledger, Apache-2.0. Private source; public APK-only distribution planned at Flo-Ari/Bookee-Releases. No real ledger data in Git, tags, APK, or preview.

## 功能
- 年结余、月/年账单逐行收支、周/月/年趋势与分类统计、明细、日历、预算。
- 先选分类与日期，再通过应用内数字键盘录入金额（加减、退格、清空）和备注。
- 分类四列方格；自定义、编辑图标/名称，删除前迁移有关明细、历史汇总与预算。
- 浅色、深色、跟随系统；SQLite 本地保存设置。
- XLSX 文件迁移（格式 v3，兼容 v1/v2）；金额保存为整数分。
- 手动云备份：Cloudflare 私有 Worker 或 Android 文件提供程序（Google Drive、OneDrive，取决于已安装和登录的云盘应用）。
- 更新独立于云备份：公开 APK Release（含预发布）、SHA-256、Android 签名和版本检查；无公开更新清单时进入私有发布页。手机不需要内置 GitHub Token 或 Worker。

## DDD
- `lib/domain`：实体、值规则、分类迁移、仓储接口。
- `lib/application`：用例服务，组织领域操作。
- `lib/infrastructure`：SQLite / 模拟仓储、工作簿、云端备份、更新。
- `lib/presentation`：Flutter 页面、对话框、主题。根路径只保留兼容导出和入口。

## 测试
```bash
python3 tools/prepare_platforms.py
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run -d chrome
```
GitHub Actions 构建 browser-preview 和 android-debug-apk；登录私有源码仓库下载。CI 通过后发布私有测试 tag（预发布）。浏览器预览为模拟数据。调试 APK 不适合长期使用。Android applicationId 不变；正式发布必须保持同一永久签名。第一次旧测试版签名不同，须先导出并确认账本备份，再迁移到正式签名版本。

## 发布
Git 使用 SHA-1 对象 ID；新 APK 仅提供 SHA256SUMS 和 update.json（不另附 SHA1SUMS）。CI 需要受限的公开仓库发布授权及永久 Android 签名，以 GitHub Secrets 保存，不进入源码、APK 或账本。发布仓库只存发行说明、APK 和校验清单，不存代码/真实数据。缺少授权或签名时，CI 仅提供测试构建，不发布不可靠的正式版。

Cloudflare 仅用于私有备份：配置 R2 私有 bucket、独立 BACKUP_TOKENS 后部署 cloud/，应用中填写 HTTPS URL 与独立令牌。Google Drive 和 OneDrive 走 Android 系统文件选择器；需云盘应用实际提供文档位置，并非直接 OAuth API。无自动上传。
