# bookee iOS

与 Android 共用 Flutter / SQLite / DDD 与 XLSX v5 数据契约。iOS 应用标识为
`cn.personal.ledger.bookee`，最低 iOS 15（最终以安装包 Info.plist 为准）。
GitHub 发行的 IPA 未使用付费证书，**必须由 SideStore 在用户设备上完成签名**。
不要上传 Apple 账户密码、配对文件或证书到 GitHub/Codex。

## 首次设置（MacBook Air）

1. 在 iPhone 安装 LocalDevVPN；在 Mac 按 [官方准备指南](https://docs.sidestore.io/docs/installation/prerequisites) 安装 iloader。
2. USB 连接，信任电脑，iloader 登录自己的 Apple 账户，选择 Install SideStore (Stable)。
3. 在 iPhone 信任开发者；iOS 16+ 打开开发者模式；连接 Wi-Fi 与 LocalDevVPN。
4. SideStore 登录同一个账号，My Apps 中先刷新 SideStore 自身，确保有效期恢复。
5. 在 [GitHub 最新发行](https://github.com/Flo-Ari/bookee/releases/latest) 下载 bookee.ipa，或添加软件源：
   https://github.com/Flo-Ari/bookee/releases/latest/download/sidestore.json
   在 SideStore 中导入并安装，之后无需电脑。软件源发布前不可使用。
6. 打开 bookee，确认能离线新增、关闭重开后保留、Excel 导出与导入。

## 日常续签

- 快捷指令 → 自动化 → 每天固定时间（建议稳定 Wi-Fi 下），选立即运行。
- 如果本机提供 VPN 动作，连接 LocalDevVPN；否则预先连接。等待 5 秒；
  SideStore 的 Refresh All Apps；成功后显示通知。若动作/锁屏失败，手动刷新。
- 开启 SideStore 与快捷指令的通知。刷新失败可能使快捷指令直接停止，因此另设一个
  每日独立提醒，检查成功通知和 SideStore 剩余天数，不等到最后一天。
- 失败时检查 Wi-Fi、VPN、账号，进入 My Apps 手动 Refresh All；配对文件失效需 Mac 重新配对。
  SideStore 已过期则需 Mac 重新安装 SideStore。**不要卸载 bookee**，平时保留独立 Excel 备份。
- bookee 的「续签与更新」入口提供设置指引、打开快捷指令、复制软件源；
  无权读取 SideStore 的签名到期时间、续签结果或替其他应用签名，不显示伪造状态。
- bookee「检查更新」验证 IPA 的 GitHub 清单、大小、SHA-256 后提供系统分享；
  可保存至文件再在 SideStore 导入，或直接从软件源检查更新。使用同一个签名 Apple 账号覆盖。

## 开发与构建

macOS + Xcode + Flutter：

```sh
python3 tools/prepare_ios.py
flutter pub get
flutter build ios --release --no-codesign
```

CI 将 iPhoneOS 的 Runner.app 打包为 IPA，检查架构、标识、版本，生成独立
iOS 更新清单与 SideStore 源；Android APK 的永久签名流程保持不变。
无需开发者会员或苹果凭证进入 CI。iPhone 真机签名及续签必须实测。
