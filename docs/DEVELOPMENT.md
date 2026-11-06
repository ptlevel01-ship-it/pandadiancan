# 运行与开发说明

## 环境

- Flutter 3.35 或更高版本（项目使用 Dart SDK `^3.9.2`）。
- H5 调试需要桌面 Chrome。
- Android 调试需要 Android SDK 和设备/模拟器。
- iOS 调试、签名和归档需要 macOS 与 Xcode。

## 获取依赖并运行 H5

在项目根目录打开 PowerShell：

```powershell
flutter pub get
flutter run -d chrome --dart-define=API_TYPE=h5
```

H5 页面可通过 `?route=` 打开已迁移的源页面，例如：

```text
http://localhost:xxxxx/?route=pages%2Fother%2Freserve%2Findex
```

应用内导航会同步浏览器地址，浏览器前进/后退可切换页面。页面路由从原页面路径映射到 Flutter 页面。

## Android 调试

```powershell
flutter devices
flutter run -d <设备ID> --dart-define=API_TYPE=h5
```

## iOS 调试

在 macOS 安装 Xcode 后，于项目根目录运行 `flutter pub get`，再使用 `flutter devices` 查看设备并用 `flutter run -d <设备ID>` 启动。签名和设备配置由 Xcode 管理。

## 常用依赖

网络请求使用 `http`，语言和接口参数使用 `shared_preferences` 保存，网络图片使用 `cached_network_image`，扫码使用 `mobile_scanner`，视频使用 `video_player`。实际依赖版本以 `pubspec.lock` 为准。
