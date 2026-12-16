# 每版验收（无需先安装 APK）

## A. 同一套 Flutter UI：桌面浏览器
在 Windows/macOS/Linux 安装 Flutter 后，在项目根目录运行：
```bash
python tools/prepare_platforms.py
flutter pub get
flutter run -d chrome
```
浏览器会打开 Flutter 应用，使用模拟年度数据和内存存储，修改代码后可热重载。打开开发者工具，使用 390×844 或任意 Android 手机尺寸。刷新即重置模拟数据，不会读取你的真实账本。
如果不想安装 Flutter，GitHub Actions 的 Verify and build 完成后下载 browser-preview 工件，解压，进入包含 index.html 的目录，运行：
```bash
python -m http.server 8080
```
打开 http://localhost:8080/。也可以直接运行解压后的 `python 打开预览.py`，脚本会自动启动仅本机可访问的 Web 服务器并打开浏览器。不要将真实账本部署在公开测试网页。
此 Web 构建与 Android 共用 UI/统计/Excel 逻辑，实际 SQlite、安卓安装器、权限和原生分享要用 B 验证。

## B. Android Studio Emulator（不使用真机）
创建一台 API 35+ Android 虚拟设备：
```bash
flutter devices
flutter run -d <emulator-id>
```
这里验证实际 SQLite、重启后数据保存、飞行模式、导入导出、APK 覆盖升级、系统授权弹窗；模拟器和手机仍存在厂商差异。应使用测试账本，不上传真实记录。

## C. 每版自动化
- flutter analyze --no-fatal-infos
- flutter test（金额、周期统计、Excel 往返、更新清单、基础记账 UI）
- node --test cloud/worker.test.js（备份与更新代理）
- GitHub Actions 构建 Web + Android APK；有永久签名密钥的 tag 才能发布正式覆盖更新。
- 每个版本提供 commit SHA、tag、测试结果、未验证项目、新增/删除功能、风险说明。

## 验收清单
| 功能 | 操作 | 预期 |
|---|---|---|
| 周/月/年 | 选择不同周期、上一/下一 | 仅展示该周期真实明细；历史总额只出现在相应年度 |
| 支出/收入 | 新增两笔 | 对应类型金额增加 |
| 小数金额 | 输入 0.01、12.35、1.234、负数 | 前两条正确，后两条被拒绝 |
| 自定义分类 | 新建分类后保存 | 该分类统计和明细可见 |
| 编辑/删明细 | 修改金额，再删除 | 汇总值随之变化 |
| 离线（模拟器） | 飞行模式新增账单，退出并重开 | 数据保留，无网络请求 |
| xlsx | 导出，修改副本，再导入 | 没有重复追加；确认之后才替换 |
| 恢复取消 | 选择文件并取消替换 | 原数据不变 |
| 错误 xlsx | 表头/日期/金额不合法 | 拒绝导入，数据库未改变 |
| 备份（配置后） | 手动上传、另设备恢复 | 分用户隔离，原表一致 |
| 更新 | 高 versionCode + 同一签名 + 正确校验 | 弹出系统安装确认 |
| 更新安全 | 改 APK、旧版本号、不同签名 | 拒绝，不删除原数据库 |
| 回归 | 更新后启动原账本 | 历史数据及明细仍在 |

## D. 反馈方式
每次验收在对话中直接贴截图、短视频或按下面模板写 GitHub Issue：
```
版本 / commit:
设备或浏览器:
正在进行的操作:
期望结果:
实际结果:
截图 / 复现步骤:
```
可以直接在仓库 issues 标注 enhancement/bug；每次开发以可复现验收结果为准。
