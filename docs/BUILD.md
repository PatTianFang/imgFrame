# 构建说明

本项目已验证 Android APK 和 Windows Release 打包流程。推荐直接使用仓库脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1
```

脚本会执行：

- `flutter pub get`
- `flutter analyze`
- `flutter test --no-pub`
- `flutter build windows --release`
- `flutter build apk --release`
- 复制 APK 到 `dist/imgFrame-android-release.apk`
- 压缩完整 Windows Release 目录到 `dist/imgFrame-windows-x64.zip`

如果只想复用已完成的依赖检查，可以跳过分析或测试：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -SkipAnalyze -SkipTests
```

如需同时构建 Web：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -BuildWeb
```

## 环境

推荐环境：

- Flutter `3.44.0` 或更新稳定版。
- Dart `3.12.0` 或 Flutter 自带版本。
- Windows 构建：Visual Studio 2026，启用 Desktop development with C++。
- Android 构建：Android SDK、Platform SDK、Build Tools，并接受 SDK 许可证。

如果 Flutter 未加入 PATH，脚本默认使用：

```text
D:\Flutter\flutter\bin\flutter.bat
```

如本机路径不同，可显式传入：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -Flutter 'D:\Flutter\flutter\bin\flutter.bat'
```

脚本会优先读取 `android/local.properties` 里的 `sdk.dir` 作为 Android SDK 路径，找不到时再回退到 `ANDROID_HOME` / `ANDROID_SDK_ROOT`；仍未找到则直接报错。也可显式覆盖：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -AndroidSdk 'C:\Users\PatTi\AppData\Local\Android\sdk'
```

JDK 会优先使用 `.tools/jdk/` 下的便携 JDK；如需覆盖：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -JavaHome 'F:\Programme\imgFrame\.tools\jdk\jdk-21.0.11+10'
```

如果依赖已经同步完成，也可以跳过 `pub get`：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -SkipPubGet
```

脚本会设置项目内 Pub cache：

```text
.tools/pub-cache
```

这样可以减少 Windows 跨盘缓存导致的 Android/Kotlin 构建问题。

## Windows

手动构建命令：

```powershell
flutter pub get
flutter build windows --release
```

产物目录：

```text
build/windows/x64/runner/Release/
```

分发时必须保留整个 `Release` 目录，而不是只复制 `img_frame.exe`。仓库脚本会生成：

```text
dist/imgFrame-windows-x64.zip
```

Windows 插件构建需要符号链接权限。如果出现以下提示：

```text
Building with plugins requires symlink support.
Please enable Developer Mode in your system settings.
```

需要开启 Windows 开发者模式，或使用管理员 PowerShell 构建：

```powershell
start ms-settings:developers
```

## Android

首次构建前确认 Android SDK 和许可证：

```powershell
$env:ANDROID_HOME = 'C:\Users\PatTi\AppData\Local\Android\sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME

flutter doctor -v
& "$env:ANDROID_HOME\cmdline-tools\latest\bin\sdkmanager.bat" --licenses
```

手动构建 APK：

```powershell
flutter pub get
flutter build apk --release
```

APK 默认产物：

```text
build/app/outputs/flutter-apk/app-release.apk
```

仓库脚本会复制为：

```text
dist/imgFrame-android-release.apk
```

当前 Android release 使用 `android/app/build.gradle.kts` 中的 debug 签名配置，仅适合本地安装测试。上架应用商店前应配置正式签名，并使用 App Bundle：

```powershell
flutter build appbundle --release
```

Flutter 3.44 构建时会提示 Kotlin Gradle Plugin 未来版本兼容性警告。当前版本仍可成功构建；后续升级 Flutter 或插件时，应按 Flutter 官方迁移指引迁移到 Built-in Kotlin。

## 便携 Android 工具链

仓库提供安装脚本：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\install_android_toolchain.ps1
```

脚本会下载 JDK、Android command-line tools、platform-tools、Android platform 和 build-tools 到 `.tools/`。如果网络无法访问 Adoptium 或 `dl.google.com`，需要手动安装 Android Studio 或配置可访问的网络环境。

## Web

Web 不是默认发布目标。需要时可手动构建：

```powershell
flutter pub get
flutter build web --release
```

或通过发布脚本附带构建：

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build_release.ps1 -BuildWeb
```

产物目录：

```text
build/web
```

压缩包：

```text
dist/imgFrame-web.zip
```
