# H5 部署说明

当前目录是源码，尚未生成发布文件。正式部署前，在可用 Flutter 环境中运行：

```powershell
flutter build web --release
```

构建结果位于 `build/web/`。将目录内容部署到静态站点根目录。若部署在子路径，按站点路径设置 base href，例如：

```powershell
flutter build web --release --base-href /customer/
```

H5 内部路由通过应用入口和 `?route=` 参数保留，所以静态站点应在应用入口返回 `index.html` 并保留查询参数。

生产环境应使用 HTTPS。浏览器相机扫码只在 HTTPS 或 localhost 安全上下文中可用；无法授权时仍可手动粘贴二维码。

同源 API 可在 Web 服务层将 `/channelApi/` 反向代理到 Laravel。跨域 API 需配置允许 H5 域名访问，并在应用“接口设置”中填写不含 `/channelApi` 的 API 根地址。租户号需填写实际值。部署前请完成 API 配置，并验证登录、门店与菜单数据。
