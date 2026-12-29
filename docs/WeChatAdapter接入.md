# WeChatAdapter 接入

`LampsSDK/WeChatAdapter` 让游戏 H5 通过 `lamps.thirdPartyPay.order` 调起微信支付。打开它会带上 `LampsSDK/Pay`。Core 不含支付编排，也不链接微信 SDK。宿主自己提供微信 SDK，Lamps 只编 Pay 和 Adapter。

只接 Core、不接 `Pay` 时，支付 Bridge 不会注册，`bridgeReady.payChannels` 为 `[]`。接了 `Pay` 但没接 `WeChatAdapter` 时，`payChannels` 不会出现 `wxpay`；H5 仍可调用支付 Bridge，但会失败，`detail.msg` 为 `宿主未集成微信 SDK`。

客户端回包只表示微信收银台结果。到账以服务端查单或微信支付通知为准。

## 1. 接入前准备

1. 在[微信开放平台](https://open.weixin.qq.com/)创建移动应用，拿到 AppID，并开通微信支付。
2. 登记 iOS Bundle ID 和 Universal Link。Universal Link 必须是 `https`，路径不要带 query，并加上通配，例如 `https://your.domain/app/` 对应站点 `paths` 配 `/app/*`。
3. 宿主工程已集成一份微信 SDK。推荐官方 `WechatOpenSDK-XCFramework`。不要再让 Lamps 拉第二份微信 SDK。
4. 服务端能按微信 App 支付要求下单，并把 `backInfo` 交给 H5。

`LampsSDK/WeChatAdapter` 不声明微信 SDK 依赖。源码模式会 `import WeChatSDK`。官方 XCFramework 的 module 名是 `WechatOpenSDK`，Adapter 自带一份 `WeChatSDK` module map，编译时要能找到 `WXApi.h`。

## 2. CocoaPods

在宿主 `Podfile` 打开 Adapter，并自行引入微信 SDK：

```ruby
pod 'LampsSDK', :git => 'https://github.com/HoorahTech/lamps-ios-sdk.git', :branch => 'main', :subspecs => [
  'Core',
  'WeChatAdapter'
]

# 宿主已有微信 SDK 时不要再写下面这行。
# WechatOpenSDK 的 .a 排除模拟器 arm64，模拟器请用 XCFramework。
pod 'WechatOpenSDK-XCFramework', '2.1.0'
```

本地联调把 `LampsSDK` 改成 `:path => '../lamps-ios-sdk'`。

源码模式（`LampsSDK.podspec` 里 `use_binary = false`）默认把头文件路径写成虎扑 SNS 目录。三方 App 的微信 SDK 不在那里，需要在 `post_install` 把实际路径挂到 `LampsSDK`，并保证微信 SDK 先展开再编译 Adapter：

```ruby
def lamps_wire_wechat_sdk(installer)
  lamps = installer.pods_project.targets.find { |t| t.name == 'LampsSDK' }
  return unless lamps

  framework_paths = [
    '"${PODS_ROOT}/WechatOpenSDK-XCFramework"',
    '"${PODS_XCFRAMEWORKS_BUILD_DIR}/WechatOpenSDK-XCFramework"'
  ]
  header_paths = [
    '"${PODS_ROOT}/WechatOpenSDK-XCFramework/WechatOpenSDK.xcframework/ios-arm64/WechatOpenSDK.framework/Headers"',
    '"${PODS_XCFRAMEWORKS_BUILD_DIR}/WechatOpenSDK-XCFramework/WechatOpenSDK.framework/Headers"'
  ]

  lamps.build_configurations.each do |config|
    fsp = config.build_settings['FRAMEWORK_SEARCH_PATHS']
    fsp = fsp.is_a?(Array) ? fsp.dup : [fsp || '$(inherited)']
    framework_paths.each { |path| fsp << path unless fsp.include?(path) }
    config.build_settings['FRAMEWORK_SEARCH_PATHS'] = fsp

    hsp = config.build_settings['HEADER_SEARCH_PATHS']
    hsp = hsp.is_a?(Array) ? hsp.dup : [hsp || '$(inherited)']
    header_paths.each { |path| hsp << path unless hsp.include?(path) }
    config.build_settings['HEADER_SEARCH_PATHS'] = hsp
  end

  wechat = installer.pods_project.targets.find { |t| t.name == 'WechatOpenSDK-XCFramework' }
  lamps.add_dependency(wechat) if wechat
end

post_install do |installer|
  lamps_wire_wechat_sdk(installer)
end
```

微信 SDK 不在 `WechatOpenSDK-XCFramework` 时，把上面的路径改成宿主实际目录。二进制模式（`use_binary = true`）编的是已出好的 `LampsWeChatAdapter.xcframework`，运行时仍要链接宿主自己的微信 SDK，并在 `Other Linker Flags` 加上 `-ObjC`。

改完 `Podfile` 后执行 `pod install`。

## 3. 手动 Framework

产物里取：

- `LampsSDK.xcframework`
- `LampsPay.xcframework`
- `LampsSDKResources.bundle`
- `Adapters/LampsWeChatAdapter.xcframework`
- 宿主自己的微信 SDK

不要再拖一份 Lamps 提供的微信包，产物里没有 `ThirdParty` 微信目录。`Other Linker Flags` 加 `-ObjC`，保证 Adapter 的 `+load` 能注册。详细组合见 [scripts/FRAMEWORK_INTEGRATION.md](../scripts/FRAMEWORK_INTEGRATION.md)。

## 4. 工程配置

下面三项都要配，缺一项都可能导致无法拉起微信，或支付完成后回不到宿主。

### URL Types

把微信开放平台 AppID 写入 Info.plist 的 `CFBundleURLSchemes`。微信回跳 Scheme 就是这个 AppID，例如 `wx1234567890abcdef`。

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>weixin</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>wx1234567890abcdef</string>
    </array>
  </dict>
</array>
```

如果宿主还有支付宝等其它 Scheme，另起一项，不要覆盖。

### Associated Domains

打开 Associated Domains，加入 `applinks:your.domain`。域名、路径要和微信开放平台、`LampsSDKConfig.wechatUniversalLink` 一致。站点上的 `apple-app-site-association` 需要带通配路径。

可用 Safari 打开 Universal Link 再拼一段随机路径，确认能出现打开本 App 的入口。

### LSApplicationQueriesSchemes

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
  <string>weixin</string>
  <string>weixinULAPI</string>
  <string>weixinURLParamsAPI</string>
</array>
```

这三项给微信 SDK 查询微信是否安装、是否支持 Universal Link 和 URL 传参。用 Xcode 27 编译且在 iOS 27 运行时，只有前 25 项生效，请把它们放在前面。缺 `weixin` 或 `weixinULAPI` 时，`registerApp` 会失败。

## 5. 启动配置

在 `Lamps.start` 之前设置 Universal Link。每个 App 用自己的值，不要带多余空格。

```swift
import LampsSDK

let config = LampsSDKConfig()
config.appId = "your-app-id"
config.wechatUniversalLink = "https://your.domain/app/"
Lamps.start(config: config) { success, error in
    if !success {
        print(error?.localizedDescription ?? "")
    }
}
```

```objc
LampsSDKConfig *config = [LampsSDKConfig new];
config.appId = @"your-app-id";
config.wechatUniversalLink = @"https://your.domain/app/";
[Lamps startWithConfig:config completion:^(BOOL success, NSError *error) {
    if (!success) {
        NSLog(@"%@", error.localizedDescription);
    }
}];
```

未设置时不影响启动，发起微信支付会失败，`detail.msg` 为 `未配置微信 Universal Link`。`Lamps.wechatUniversalLink` 可读最近一次 `start` 的值。

宿主不必自己调用 `WXApi.registerApp` 来完成 Lamps 支付。Adapter 会在每次下单时用本次 `backInfo.appid` 和上述 Universal Link 注册。

## 6. 接收回跳

微信支付完成后，微信可能走 URL Scheme，也可能走 Universal Link。两条都要交给 SDK。`handleOpenURL` / `handleOpenUniversalLink` 只在存在进行中的 Lamps 微信支付，且微信 SDK 接住这次回跳时返回 `true`。返回 `false` 时，宿主继续处理自己的微信登录、分享或支付。

有 Scene 时，系统会把回跳送到 SceneDelegate，AppDelegate 和 SceneDelegate 都建议接上。冷启动时还要处理 `connectionOptions`。

```swift
func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
) -> Bool {
    if Lamps.handleOpenURL(url) { return true }
    return false
}

func application(
    _ application: UIApplication,
    continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
) -> Bool {
    if Lamps.handleOpenUniversalLink(userActivity) { return true }
    return false
}

func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    for context in URLContexts where Lamps.handleOpenURL(context.url) {
        return
    }
}

func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    if Lamps.handleOpenUniversalLink(userActivity) { return }
}

func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
) {
    for context in connectionOptions.urlContexts where Lamps.handleOpenURL(context.url) {
        break
    }
    for activity in connectionOptions.userActivities where Lamps.handleOpenUniversalLink(activity) {
        break
    }
}
```

```objc
- (BOOL)application:(UIApplication *)app
            openURL:(NSURL *)url
            options:(NSDictionary<UIApplicationOpenURLOptionsKey,id> *)options {
    if ([Lamps handleOpenURL:url]) { return YES; }
    return NO;
}

- (BOOL)application:(UIApplication *)application
continueUserActivity:(NSUserActivity *)userActivity
 restorationHandler:(void (^)(NSArray<id<UIUserActivityRestoring>> * _Nullable))restorationHandler {
    if ([Lamps handleOpenUniversalLink:userActivity]) { return YES; }
    return NO;
}
```

宿主如果已经把微信回调交给自己的 `WXApiDelegate`，先问 Lamps。Lamps 返回 `false` 再走宿主自己的处理，避免抢走非 Lamps 发起的支付。

## 7. H5 调用

先调 `lamps.common.bridgeReady`。接入成功后：

- `supportedBridges` 包含 `lamps.thirdPartyPay.order`
- `payChannels` 包含 `wxpay`

下单方法是 `lamps.thirdPartyPay.order`，微信渠道传 `wxpay`。

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `channel` | string | 是 | 固定 `wxpay` |
| `backInfo` | object | 是 | 服务端签好的微信下单参数 |
| `backInfo.appid` | string | 是 | 微信 AppID，须与 URL Types 中的 Scheme 一致 |
| `backInfo.partnerid` | string | 是 | 商户号 |
| `backInfo.prepayid` | string | 是 | 预支付单号 |
| `backInfo.package` | string | 是 | 固定 `Sign=WXPay` |
| `backInfo.noncestr` | string | 是 | 随机串 |
| `backInfo.timestamp` | string / number | 是 | 秒级时间戳 |
| `backInfo.sign` | string | 是 | 签名 |

```js
window.webkit.messageHandlers.chatMessage.postMessage({
  method: 'lamps.thirdPartyPay.order',
  id: 'pay_1',
  data: {
    channel: 'wxpay',
    backInfo: {
      appid: 'wx1234567890abcdef',
      partnerid: '1900000109',
      prepayid: 'wx201410272009395522657a690389285100',
      package: 'Sign=WXPay',
      noncestr: '5K8264ILTKCH16CQ2502SI8ZNMTM67VS',
      timestamp: '1412000000',
      sign: '...'
    }
  }
});
```

`backInfo` 必须由服务端生成。客户端不要自己拼签名。

## 8. 回包

支付宝和微信使用同一结构。`status` 为 `success` / `cancel` / `fail`。`detail.code` 是微信 `errCode` 的字符串，`detail.msg` 是 `errStr`。

| `errCode` | Bridge 回调 | `status` |
| --- | --- | --- |
| `0` | success | `success` |
| `-2` | error | `cancel` |
| 其它 | error | `fail` |

成功示例：

```json
{
  "channel": "wxpay",
  "status": "success",
  "detail": {
    "code": "0",
    "msg": ""
  }
}
```

参数不合法、未安装微信、注册失败或无法拉起微信时，走 error 回调，`status` 为 `fail`，`detail.code` 为空，`detail.msg` 为原因：

| `detail.msg` | 常见原因 |
| --- | --- |
| `缺少 channel` | 没传渠道 |
| `backInfo 为空` / `backInfo 不完整` | 下单参数缺失 |
| `未配置微信 Universal Link` | `start` 时没设 `wechatUniversalLink` |
| `未安装微信` | 设备没有微信，或 `LSApplicationQueriesSchemes` 未生效导致误判 |
| `微信注册失败` | AppID、Universal Link、Associated Domains 或查询 Scheme 不匹配 |
| `无法发起微信支付` | `WXApi.send` 失败 |
| `宿主未集成微信 SDK` | 没打开 `WeChatAdapter`，或运行时没链上微信 SDK |
| `暂不支持该支付渠道` | `channel` 不是 `alipay` 或 `wxpay` |

## 9. 验收

1. `bridgeReady.payChannels` 含 `wxpay`。
2. 真机已安装微信，能从游戏页拉起收银台。
3. 支付成功、取消后都能回到宿主，H5 收到对应 `status`。
4. 宿主自己的微信登录、分享、支付在没有 Lamps 支付进行中时仍可回跳。
5. 服务端查单结果与客户端展示一致。

## 10. 注意

- 模拟器通常无法完成真实微信支付，请用真机。
- 同一宿主只保留一份微信 SDK。
- `backInfo.appid`、URL Types、开放平台 AppID 必须是同一个值。
- Universal Link、Associated Domains、开放平台登记值必须一致。
- 客户端成功回调不能直接当做到账。
