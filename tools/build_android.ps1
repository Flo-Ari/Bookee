$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
python tools/prepare_platforms.py
if ($LASTEXITCODE -ne 0) { throw "平台工程生成失败" }
flutter pub get
if ($LASTEXITCODE -ne 0) { throw "依赖安装失败" }
flutter analyze --no-fatal-infos
if ($LASTEXITCODE -ne 0) { throw "静态检查失败" }
flutter test
if ($LASTEXITCODE -ne 0) { throw "测试失败" }
flutter build apk --debug
if ($LASTEXITCODE -ne 0) { throw "构建失败" }
Write-Host "APK: build/app/outputs/flutter-apk/app-debug.apk"
