# 云贝餐饮 Flutter 用户端

用户端使用 Flutter 重建，可运行于 H5、Android 和 iOS。界面迁移以原小程序源码为参照，不依赖小程序运行时或小程序登录；当前支持简体中文、English 和 Bahasa Indonesia。按需求不接入在线支付。本目录为干净源码交付，不包含 Flutter 缓存、机器专属配置或正式构建产物。

## 目录说明

- `lib/`：Flutter 页面、导航、本地化和接口客户端。
- `assets/`：源项目用到的用户端图片资源。
- `web/`：H5 启动页、图标和 Web 应用配置。
- `android/`、`ios/`：原生容器工程。
- `pubspec.yaml`、`pubspec.lock`：依赖和锁定版本。
- `docs/`：开发、运行、接口、语言和迁移范围说明。

## 快速运行

先安装 Flutter 3.35 或更高版本及 Dart 3.9 或更高版本，再在项目根目录执行：

```powershell
flutter pub get
flutter run -d chrome --dart-define=API_TYPE=h5
```

没有配置可访问的后端和租户号时，页面仍可打开预览，依赖服务端的门店、菜单、会员等内容不会有真实数据。配置方式见 [docs/API_CONFIGURATION.md](docs/API_CONFIGURATION.md)。

详细步骤见：

- [运行与开发说明](docs/DEVELOPMENT.md)
- [H5 部署说明](docs/H5_DEPLOYMENT.md)
- [接口配置说明](docs/API_CONFIGURATION.md)
- [语言说明](docs/LANGUAGES.md)
- [迁移范围与限制](docs/MIGRATION_SCOPE.md)
- [交付文件清单](docs/DELIVERY_MANIFEST.md)

本次未执行 `flutter build`，没有生成 H5、APK 或 IPA 发布包。
