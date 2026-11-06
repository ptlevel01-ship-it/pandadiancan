# 后端接口配置

## 当前状态

此交付未附带可访问的线上 API 根地址或租户号。没有这些值时，H5 可以启动预览，但登录、门店、菜单、会员、预约和积分等依赖后端的功能不能取得真实业务数据。

## 配置方式

在应用的“接口设置”中填写 API 根地址和租户号并保存。API 根地址填写域名根地址，例如 `https://api.example.com`，不要把 `/channelApi` 拼进去。客户端会自行请求 `/channelApi/...`。

也可在启动时预设：

```powershell
flutter run -d chrome `
  --dart-define=API_TYPE=h5 `
  --dart-define=API_BASE_URL=https://api.example.com `
  --dart-define=UNIACID=<实际租户号>
```

若 H5 与 API 同源，可不传 `API_BASE_URL`，程序默认使用当前网页来源。跨域部署需由 API 服务或代理允许 H5 所在域名访问。

## 通道标识与认证

请求通过 `lib/api.dart` 统一发送至 `channelApi`，包含 `appType`、模块 `yb_wm_v3`、租户号、门店、用户和 Bearer token 等头/参数。随 Laravel 源码客户端类型配置使用 `API_TYPE=h5`；这个值只是后端请求通道标记，不会加载小程序。

登录使用手机号验证码接口。真实短信发送、账号登录和业务数据均需后端 API 正常工作。

## 二维码

Flutter 相机组件读取二维码；也可以在扫码页面手动粘贴内容。普通点餐链接和包含 `storeId`、`shopId`、`tableId`、`scene` 的参数可识别。原小程序私有二维码解析依赖 `smjhm`，所提供 Laravel 路由没有该接口；需后端提供兼容解析接口后才能解析这类私有格式。
