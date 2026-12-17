# Pocket Ledger · 日常账本

Android-first offline ledger. Native Flutter + SQLite, portable Excel, optional private cloud backup and manual signed APK updates. Original project: Apache-2.0. Repository intended to be private.

## 数据隐私
源码只包含模拟数据与分类名称。首次安装安卓应用为空账本；真实年度汇总请从单独保管的 Excel 文件导入。用户提供的图片不含逐笔日期，因此历史汇总仅进入年度统计；切勿伪造明细。Git 和发布 APK 不携带私人消费金额。

## 功能
- 收入/支出、周/月/年统计、分类排行和占比环形图、按日/月的明细消费趋势。
- 分类快捷录入、历史备注建议、明细搜索筛选、收支日历和指定日期补记。
- 按自然月的总预算和分类预算、超支提示；预算保存于 SQLite，并随 Excel 与手动云备份迁移。旧版 Excel 可直接导入。
- SQLite 整数分存储；Excel .xlsx 人民币元，双向导入导出；导入完整替换，二次确认。
- 无需联网使用，手动共享 Excel 到云盘，或使用私有 R2 备份。
- Android 设置中手动检查应用更新，私有 GitHub Release 经 Worker 转发；校验 SHA-1、SHA-256、应用 ID、版本号及签名，由 Android 系统确认安装。
- 浏览器 QA 模式共用 Flutter UI，用模拟数据、内存存储；不接触真实账本或安装 APK。

## 运行与验证
安装 Flutter SDK、Python 3、Android Studio SDK，运行 flutter doctor。

```bash
python tools/prepare_platforms.py
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run -d chrome     # 浏览器预览
flutter run -d <device>   # 模拟器/Android 真机
```
Windows: powershell -ExecutionPolicy Bypass -File .\tools\build_android.ps1
macOS/Linux: bash tools/build_android.sh
调试 APK: build/app/outputs/flutter-apk/app-debug.apk。
**调试 APK 不应作为长期生产安装包**，不同机器的调试签名可能变化。正式签名后才开始长期使用。所有验收方法见 [docs/QA.md](docs/QA.md)。

## 版本与 Git
- Apache-2.0，Git SHA-1 对象格式（40 字符提交 SHA）；APK 同时发布 SHA-1 和 SHA-256，不能只依赖 SHA-1 防篡改。
- v0.1.0-alpha.1 是开发基线，未通过真机测试，不是稳定发布。
- 每次更新 pubspec.yaml 的 version: X.Y.Z+N，其中 N 必须严格增加；打匹配版本的 annotated tag。
- 同一 Android applicationId: cn.personal.ledger.pocket_ledger，以及同一 release keystore。不要改变，否则无法正常覆盖升级。
- GitHub CI 对 main、PR、tag 运行测试与构建。私有仓库的 artifacts 需登录授权下载。签名秘密齐全时，tag 流程才自动创建带 APK/update.json/校验值的 Release。

## 私人发布：签名
用户在自己的设备上生成永久 release keystore，妥善离线备份，不要在聊天或 Git 提供私钥/密码。
```bash
keytool -genkeypair -v -keystore pocket-ledger.jks -keyalg RSA -keysize 4096 -validity 10000 -alias pocket-ledger
```
GitHub repo → Settings → Secrets and variables → Actions：
- ANDROID_KEYSTORE_BASE64（JKS 文件 Base64 内容）
- ANDROID_KEYSTORE_PASSWORD
- ANDROID_KEY_ALIAS
- ANDROID_KEY_PASSWORD

使用 GitHub Actions runner 生成签名 APK；API Release 资产下载权限只限私有仓库使用者。不要把 keystore 交给浏览器或提交到 Git。先安装首份 release APK，测试后再开始长期记账。

## 云端备份及私有 GitHub 更新
在 Cloudflare 创建私有 R2 Bucket pocket-ledger-backups，禁止公开访问，进入 cloud/：
```bash
npm install
npx wrangler login
npx wrangler secret put BACKUP_TOKENS
npx wrangler secret put GITHUB_READ_TOKEN
npm run deploy
```
BACKUP_TOKENS 是 JSON 对象，从随机访问令牌到独立命名空间的映射。每人生成不同随机 token（32+ 字符）。GITHUB_READ_TOKEN 为只允许 Flo-Ari/Pocket-Ledger 的 fine-grained PAT，Contents: read，不要赋予写权限。它只存于 Worker secret，不进入 APK；该代理只转发经过授权的 Release 元数据和 APK。更新检查只读取最新稳定 Release，alpha/pre-release 需手动安装测试。
应用：备份 → 配置 R2 连接，填 Worker HTTPS URL 与自己的私有访问令牌。可独立使用系统分享Excel；不要求部署 Worker。
- 手动上传将更新 latest.xlsx 并保留版本，恢复需要用户确认。
- 更新检查通过授权 Worker 获取 update.json，比较 versionCode；下载严格验证长度、SHA-1、SHA-256 和 Android 包名/签名/版本号。系统可能第一次要求允许本 app 安装未知应用，返回后重试更新。
- 文件为明文 Excel（HTTPS 和私有访问控制，不是端到端加密）；运营者/Cloudflare 账户管理员有可能接触内容。建议定期保留独立离线备份。

## 当前验证状态
源代码已实现，Node Worker 模拟测试、Python 清单与校验值验证已运行。alpha.2 已通过 CI 并发布测试 APK。alpha.3 增加预算数据库升级、Excel 向后兼容与交互回归测试，以 GitHub Actions 最新结果为准；真机、R2 部署和正式签名覆盖安装仍需验证。
