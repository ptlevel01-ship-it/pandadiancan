# 交付文件清单

本目录交付 Flutter 用户端的可编辑源码和说明文档：

- Flutter 页面、路由、状态、语言词条和 API 客户端：`lib/`
- 源项目图标和静态资源：`assets/`
- H5 启动与 Web 图标：`web/`
- Android 与 iOS 工程容器：`android/`、`ios/`
- Dart/Flutter 依赖声明与锁文件：`pubspec.yaml`、`pubspec.lock`
- 根说明：`README.md`
- 详细说明：`docs/`

已排除 `.dart_tool/`、`build/`、插件生成状态文件和 Android `local.properties` 等缓存、构建结果与本机路径配置。没有生成 APK、IPA 或 H5 发布文件。

## 当前尚需外部资料

要连接真实业务，需要部署方提供可访问的 API 根地址（不附加 `/channelApi`）和租户号，并确保服务端路由、短信、跨域及客户端 `h5` 通道可用。

## GitHub 来源状态

用户提供的 `https://github.com/ptlevel01-ship-it/pandadiancan` 在整理时显示为“仓库为空”。本目录因此以本地已经完成的 Flutter 源码为准，并非从该仓库拉取。
