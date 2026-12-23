# FrameStudio

FrameStudio 采用 Material 3 / Google 风格，当前交付 Android 手机、Android 平板和 Windows 电脑。

## 已实现

- 12 个摄影边框模板：背景模糊、水印模糊、简单参数、图中参数、底框、双参数底框、色采、水印边框、Logo 边框、头像边框、内部头像和徕卡红标。
- 本地多图片导入、缩略图图库，以及项目内置示例图片一键加载。
- 上传图片后的背景模糊、亚克力/磨砂渐变、边框留白、圆角、底框和阴影调节。
- 相机/手机品牌选择：Nikon、Canon、Sony、Fujifilm、Leica、vivo、Xiaomi、HUAWEI、Apple、Samsung。
- 原站风格字体资源：DingTalk JinBuTi 与 Barlow，均已随应用打包。
- Logo、参数、阴影和边框颜色选择。
- 头像上传、昵称编辑、PNG 导出、离线反馈评分和二维码帮助入口。
- Android 手机/平板与 Windows 响应式布局。

## 运行

```powershell
cd F:\Programme\FrameStudio
flutter pub get
flutter run -d windows
```

Android：

```powershell
flutter run -d <android-device-id>
```

## 构建

```powershell
flutter build windows --release
flutter build apk --release
```

构建产物：

- Windows 单文件版位于 `build/windows/portable/FrameStudio.exe`，复制这个 EXE 即可运行。启动时会将 Flutter 依赖展开到独立临时目录，正常退出后自动清理。
- Android：`build/app/outputs/flutter-apk/app-release.apk`

所有 logo、字体、模板图和示例照片均位于项目 `assets/` 内，运行时不读取 `F:\Programme\logo.png`、`F:\Programme\logo.ico` 或用户桌面目录，也不请求原站或其他网络资源。

## 模板渲染说明

当前预览和导出都使用 `lib/photo_frame_renderer.dart` 的独立 Canvas 绘制逻辑。不同模板不再共用同一套底部叠层：模糊模板会先把照片拉伸到整张画布并应用背景模糊，普通底框模板使用白色画布和独立圆角裁剪，水印模板分别绘制左右信息区与黄色标记，色采模板根据照片像素生成 1 到 5 个颜色圆点，头像模板按原站的顶部头像或照片内部头像位置绘制。

上传的 JPEG 会通过 `lib/photo_metadata.dart` 在本地读取 EXIF，用于生成原站格式的品牌、型号、焦段、光圈、快门、ISO、镜头和时间文字；缺少 EXIF 时使用默认参数占位。

## 品牌 SVG 资源

品牌 Logo 使用项目内置的白色 SVG 文件，来自 `Camera-Logos-SVG` 上游仓库；资源和使用声明保存在 `assets/brand_logos/` 与 `third_party/camera_logos_license.md`。应用运行时不访问网络。
