# LampsSDK

面向三方 App 的 iOS SDK：WebView + Bridge、激励视频、CM/PM/XM 监测上报。

当前仓库：`git@gitlab.hupu.com:HPBase/lamps-ios-sdk.git`

日常在 GitLab 开发，发版再同步 GitHub / CocoaPods。流程见 [`docs/开发与发版流程.md`](docs/开发与发版流程.md)。微信支付接入见 [`docs/WeChatAdapter接入.md`](docs/WeChatAdapter接入.md)。

实现语言以 **Swift** 为主。公开 API 带 `@objc`，ObjC 宿主仍可调用。

## 分阶段

| 阶段 | 内容 | 状态 |
| --- | --- | --- |
| 1 | 工程骨架、对外入口、Demo | 完成 |
| 2 | WKWebView 展示 | 完成 |
| 3 | Bridge 通信 | 完成 |
| 4 | RM / WM / CM / PM / REM 上报 | 完成 |
| 5 | 激励视频框架（不含三方广告 SDK 二进制） | 完成 |
| 6 | 穿山甲 / 优量汇 / 汇川 / Taku Adapter（宿主已有则复用） | 完成 |
| 7 | xcframework 手动集成出包 | 完成 |

## 安装

```ruby
pod 'LampsSDK', :git => 'git@gitlab.hupu.com:HPBase/lamps-ios-sdk.git', :branch => 'main'
# 本地联调：
# pod 'LampsSDK', :path => '../lamps-ios-sdk', :subspecs => ['Core', 'CSJAdapter', 'GDTAdapter', 'NoahAdapter']

# 需要顺带拉广告 SDK 时：
# pod 'LampsSDK/CSJ'    # Ads-CN（公有源）
# pod 'LampsSDK/GDT'    # GDTMobSDK（公有源）
# pod 'LampsSDK/Noah'   # 自带汇川二进制（Vendor/Noah），无需私有 NoahAdSdks
# pod 'LampsSDK/Ads'    # CSJ + GDT + Noah
# Taku 不在 Ads 里：
# pod 'LampsSDK/Taku'   # Adapter + AnyThinkiOS（公有源，版本跟随宿主）

# 使用 Noah / Ads（默认 subspec 含 Noah）且未开 use_frameworks 时，需为 OC 依赖开 modular headers：
# pod 'AFNetworking', :modular_headers => true
# pod 'SDWebImage', :modular_headers => true
# pod 'YYModel', :modular_headers => true
# 或在 Podfile 全局：use_modular_headers!

# 宿主已自带对应广告 SDK 时，只编适配代码：
# pod 'LampsSDK/CSJAdapter'
# pod 'LampsSDK/GDTAdapter'
# pod 'LampsSDK/NoahAdapter'   # 已有 NoahSDK 时用这个，勿与 Noah 同时开
# pod 'LampsSDK/TakuAdapter'   # 已有 AnyThinkiOS 时用这个，勿与 Taku 同时开
# pod 'LampsSDK/AlipayAdapter' # 宿主已有 AlipaySDK 时打开。会带上 Pay，不拉支付宝 SDK，须挂搜索路径
# pod 'LampsSDK/WeChatAdapter' # 宿主已有微信 SDK 时打开。会带上 Pay，不拉微信 SDK，须挂头文件路径
# 只接 Core、不接支付时，不要打开 Pay / AlipayAdapter / WeChatAdapter。
#
# 注意：*Adapter 不声明三方 dependency，但源码无条件 import 对应 module。
# 宿主须在 post_install 把已有 SDK 的 FRAMEWORK_SEARCH_PATHS 挂到 LampsSDK（并建议 add_dependency），
# 缺配置会编译失败；参考主工程 ios/Podfile 的 lamps_wire_host_ad_sdks_for_adapters。
# 若希望 Lamps 自己拉公有源 SDK，改用 CSJ / GDT / Noah，不要用 *Adapter。

# DevTools（独立模块，源码/二进制都 `import LampsDevTools`；建议仅 Debug 引用）：
# pod 'LampsDevTools', :git => 'git@gitlab.hupu.com:HPBase/lamps-ios-sdk.git', :branch => 'main', :configurations => ['Debug']
# 本地：pod 'LampsDevTools', :path => '../lamps-ios-sdk', :configurations => ['Debug']
# import LampsDevTools
# LampsDevTools.present(from: self)  // 可切换配置环境 prd / dev
# use_binary=true 时也可用 pod 'LampsSDK/DevTools'（引入 xcframework，同样 import LampsDevTools）
```

### 源码 / 二进制切换

根目录 [`LampsSDK.podspec`](LampsSDK.podspec) 顶部：

```ruby
use_binary = true   # true=Binary 下 xcframework；false=Classes 源码
```

| `use_binary` | Pods 里看到什么 |
| --- | --- |
| `true` | `LampsSDK/Binary/*.xcframework`（含 Adapters、DevTools；业务源码不可见） |
| `false` | `LampsSDK/Classes/**` 源码编译 |

出包允许使用 **Xcode 26 / Swift 6.2.x**，SDK 部署目标为 iOS 12.0。先将 `use_binary` 改为 `false`，再执行（Xcode 路径按本机实际位置调整）：

```bash
DEVELOPER_DIR=/Applications/Xcode26.app/Contents/Developer ./scripts/build_xcframeworks.sh
```

完成后切回 `use_binary = true` 并验证宿主集成。切换后宿主需重新 `pod install`。打开 `Pay` 或 Adapter 后，宿主需要 `-ObjC`（`Pay` / Adapter 的 `+load`）。

现有 **1.0.5～1.0.6** 标签的二进制使用 Swift 6.4.2、最低 iOS 15.0，不能视为已经兼容 Xcode 26。上述出包配置修复须重打全部模块、验证并发布新版本后才会生效；详见 [出包说明](scripts/FRAMEWORK_INTEGRATION.md#出包命令)。

本地 Demo 保持 iOS 15 的构建目标，支持在 Xcode 27.2 中开发；发布用 SDK 则通过独立 Distribution 工程按上述 Xcode 26 / iOS 12.0 基线重建。修改 Podfile 后重新运行 `pod install`，再打开 workspace：

```bash
cd Example
pod install
open LampsSDK.xcworkspace
```

## 用法

```swift
import LampsSDK

let config = LampsSDKConfig()
config.appId = "your-app-id"
config.alipayURLScheme = "your-app-alipay"
config.wechatUniversalLink = "https://your.domain/path/"
config.debugLogEnabled = true
config.userPortraits = ["sports", "game"]
Lamps.start(config: config) { success, error in
    if !success {
        print(error?.localizedDescription ?? "")
        return
    }
    // 启动时会请求配置接口；进入游戏容器且距上次成功超过 5 分钟会再请求。代码位与监测链接由 SDK 内部使用
}

// 登录后传入用户。退出登录调用 Lamps.clearUserInfo()。只保存在内存。
let user = LampsUserInfo()
user.userId = "123"
user.nickname = "昵称"
user.avatar = "https://example.com/avatar.png"
Lamps.setUserInfo(user)

// 画像变更后刷新。只更新内存，不立刻重拉配置。
Lamps.refreshUserPortraits(["sports"])

// 打开游戏中心。可不传页面，SDK 会取当前最上层 VC。
// 有宿主导航则 push；要避开宿主导航栏时用 presentGameCenter。
// urlQuery 拼到游戏中心链接上；trackParams 并入这次打开的后续行为回传。
let centerConfig = LampsGameCenterConfig()
centerConfig.urlQuery = ["from": "home"]
centerConfig.trackParams = ["entrance": "home_icon"]
Lamps.showGameCenter(config: centerConfig) { success, error in
    if !success {
        print(error?.localizedDescription ?? "")
    }
}
Lamps.presentGameCenter { success, error in
    if !success {
        print(error?.localizedDescription ?? "")
    }
}

// 直接打开某个游戏。urlQuery、trackParams 的作用与游戏中心相同。
let gameConfig = LampsGameConfig()
gameConfig.urlQuery = ["from": "banner"]
gameConfig.trackParams = ["entrance": "home_banner"]
Lamps.showGame(gameId: "2", config: gameConfig)

// 内嵌游戏中心（如 Tab 一级页）。宿主自有日夜间变化时调用 updateDayNightMode，无需重建。
if let gameView = Lamps.makeGameCenterView() {
    container.addSubview(gameView)
    // ... 约束
    gameView.updateDayNightMode(.night)
}

let webVC = LampsWebViewController(urlString: "https://www.hupu.com")
present(UINavigationController(rootViewController: webVC), animated: true)

// 游戏 H5：与上面相同，额外在右上角提供关闭按钮
let gameVC = LampsGameWebViewController(urlString: "https://example.com/game")
navigationController?.pushViewController(gameVC, animated: true)

// 也可以把 LampsWebView 当作独立视图嵌入
let webView = LampsWebView()
container.addSubview(webView)
webView.load(urlString: "https://www.hupu.com")
```

### 行为回传

SDK 回传一个 `LampsBehavior`。`event` 是打开或退出。`pageType` 是 `LampsBehaviorPageType`：`gameCenter`（游戏中心）或 `game`（游戏），埋点文案用 `pageType.name`。`data` 含 SDK 字段，以及本次 `trackParams` 平铺进去的键，同名时保留 SDK 字段。`data.type` 与 `pageType.name` 相同。`trackParams` 同时单独给出打开时传入的原表。宿主自行补 `model`、外层 `event` / `type`、用户或游客标识、事件时间和客户端版本。请在主线程设置。未设置时不回调。

`urlQuery` 只拼进页面链接，不进入行为回传。`makeGameCenterView` 本身不回传行为。从游戏中心再打开的游戏会带上中心这次的 `trackParams`。

`showGameCenter` / `showGame` 的 `completion` 仍表示「已发起跳转」。打开回传发生在页面视图加载时，`status` 为 `成功`，不等 H5 加载完成。同一次访问只回传一次；从游戏返回游戏中心不会再次报打开。地址不可用、没有容器等页面根本没创建出来时为 `失败`。H5 加载失败和失败页重试不再改变这次打开结果。页面真正关闭时回传退出，加载失败后关掉也会回传。激励视频盖住页面、从中心再打开游戏，都不算退出。`makeGameCenterView` 返回的内嵌视图不回传。

```swift
Lamps.behaviorHandler = { behavior in
    // behavior.event 为 LampsBehaviorEvent.openPage（打开页面，外层 type 用 action）
    // 或 LampsBehaviorEvent.exitPage（退出页面，外层 type 用 view）
    // 埋点事件名用 behavior.event.name。页面类型文案用 behavior.pageType.name。
    // behavior.data 直接放进宿主埋点。behavior.trackParams 是打开时传入的原表。
}
```

ObjC：`[Lamps setBehaviorHandler:^(LampsBehavior *behavior) { ... }];`，传 `nil` 清除。事件名用 `[Lamps behaviorNameForEvent:]`。页面类型文案用 `[Lamps behaviorPageTypeNameForPageType:]`。

打开页面的 `data`：

- `type`：`游戏中心` 或 `游戏`
- `status`：`成功` 表示页面视图已加载；`失败` 表示页面没创建出来
- `id`：单个游戏为游戏 ID；游戏中心为 `NSNull`
- `code`：失败为错误码；成功为 `NSNull`
- `message`：失败为错误描述；成功或描述为空时为 `NSNull`
- 其余键：本次打开传入的 `trackParams`。与上面同名的键不会覆盖

退出页面的 `data`：

- `type`：同上
- `duration`：从页面视图加载开始的前台秒数，向下取整。H5 未加载完和失败页上的停留也计入。进后台的时间不计。游戏中心包含其中的浏览和游戏时间
- `game_list`：`id`、`duration`、`ad_req`、`ad_show`、`ad_clk`、`price`。没有广告时后四项为 `0`。`price` 是曝光成功的竞胜价，单位分，不是财务结算
- 其余键：本次打开传入的 `trackParams`。与上面同名的键不会覆盖

直接打开的游戏，退出时 `game_list` 只有这一局。从游戏中心进入的游戏，退出游戏回传这一局，同时按游戏 ID 累加进该次中心访问；退出中心时 `game_list` 是合并后的列表。两边都会带上同一次游玩，宿主不要再加总。

广告只统计游戏页里的激励视频。一次 `lamps.ad.showRewardedVideo` 真正开始请求计 1 次 `ad_req`，多个代码位不加。展示成功计 `ad_show` 并把竞胜价累加进 `price`，点击计 `ad_clk`。

### 配置接口

`start` 本地校验通过后会请求一次（默认正式环境）。之后进入游戏容器时，若距上次成功更新已超过 5 分钟，会再请求一次；本次进页仍使用已有配置，不阻塞打开。

- prd: `https://api.hoorahgo.com/v1/lamps/config`
- dev: `https://api-dev.hoorahgo.com/v1/lamps/config`

测试环境请在 `LampsDevTools` 中切换；选择会写到本机，下次启动仍生效。宿主不要、也无法在 `LampsSDKConfig` 上设置环境。

Query：`appid` / `version` / `idfa` / `os` / `userPortraits`。`userPortraits` 是用户画像，一个 query，值是 JSON 字符串数组，例如 `["sports","game"]`；未设置时为 `[]`。

每次 `start` 都以本次传入的 `LampsSDKConfig.userPortraits` 为准。启动后在主线程调用 `Lamps.refreshUserPortraits`，只更新当前内存配置，不发起或取消 Config 请求；后续按现有规则触发的 Config 请求会使用更新后的值。启动前调用无效，请直接设置启动配置。

成功后 SDK 内部使用 `channelList`（广告 SDK AppId；Taku 另有 `channelAppKey`）、代码位、`token`、`cid`、`monitorLinks`，不向宿主开放。`data.cid` 是客户端 ID：有本地缓存时本次请求就会带上，否则等本次成功后再用于后续请求。IDFA 仅在宿主已获 ATT 授权时读取，SDK 不主动弹授权框。

SDK 自己发出的 HTTP 请求（配置、竞价、事件上报、监测、H5 `lamps.common.request`）都会在 Header 写入 `L-CID`，值为当前 `cid`，尚未下发时为空串。`L-UID` 只在请求 host 为 `www.lampsgame.com` 或 `lamps-api.hoorahgo.com`，且已通过 `setUserInfo` 传入用户 ID 时写入。其它域名不带 `L-UID`。用户 ID 为空或已 `clearUserInfo` 时，命中域名的请求会去掉 `L-UID`。

启动时会先读本地磁盘缓存（按 `appId` + 环境隔离），再请求网络；请求成功覆盖内存并写回缓存，失败则保留已有缓存。游戏容器上的再次请求同样如此：成功覆盖，失败保留当前配置。

### 激励视频 / Adapter

默认包含 `Core` + 穿山甲 / 优量汇 / 汇川 `*Adapter`（或 `CSJ`/`GDT`/`Noah`）。Taku 另选 `Taku` / `TakuAdapter`。

| 宿主三方 SDK 集成方式 | 应选 subspec | 说明 |
| --- | --- | --- |
| 走 CocoaPods 公有源，交给 Lamps 拉 | `CSJ` / `GDT` / `Noah` | Adapter + dependency |
| Taku | `Taku` | Adapter + `AnyThinkiOS`（公有源） |
| 本地/其它 Pod 已集成（如 HPByteThirdParty） | `CSJAdapter` / `GDTAdapter` / `NoahAdapter` / `TakuAdapter` | 无 dependency；源码模式须 post_install 挂 module 路径，否则编译失败 |

未挂搜索路径且未改用 `CSJ`/`GDT`/`Noah` 时，源码编译会立刻报错（不再静默跳过注册）。

激励视频 **不向宿主开放 Native API**。宿主打开 Web 页后，由 H5 调用 `hra.ad.showRewardedVideo`，客户端完成 load → 竞价 → show。

流程对齐 `HCADCommonRewardVideoManager`（无 getOther）。穿山甲 BD 走服务端竞价 adm，PD 仍客户端加载。

1. 读内部 `remoteConfig.rewardAdSlots`。单渠道加载超时读 `adTimeoutTime`（秒，支持小数）；未下发、非数字或小于等于 0 时默认 2 秒。穿山甲、优量汇、汇川、Taku、宿主自定义渠道共用这一超时。穿山甲服务端竞价超时仍固定 3 秒。
2. `channelId` 映射渠道：`CSJ`→穿山甲，`GDT`→优量汇，`NOAH`→汇川，`TAKU`→Taku
3. 已注册 Adapter **并行 load**
4. 全部返回后按真实价格竞价，只展示赢家（汇川/穿山甲 win-loss 回告）
5. 监测由 SDK 内部上报（RM/PM/CM/WM/REM）

```swift
// 三方广告 SDK 的 AppId 来自配置接口 `channelList.channelAppId`。
// Taku 还要读同级的 `channelAppKey` 作为 AppKey。宿主不必再传。
// 是否由 Lamps 初始化由下面四个开关决定，默认都需要。宿主自行初始化时设为 false。
// channelAppId 为空时仍跳过对应 SDK init。Taku 的 AppID 或 AppKey 为空同样跳过。
// config.initializeCSJEnabled = true
// config.initializeYlhEnabled = true
// config.initializeNoahEnabled = true
// config.initializeTakuEnabled = true

// 由 Lamps 负责 init 时可用的通用开关（有默认值，可不设）：
// config.personalizedRecommendEnabled = true  // 个性化推荐（优量汇）
// config.shakeAdsEnabled = true               // 摇一摇（穿山甲 / 优量汇）
// config.allowLocation = false                // 定位（汇川；默认禁止）
```

## 上报（RM / WM / CM / PM / REM）

监测上报由 SDK 在激励流程中自动完成，**不向宿主开放 Native API**。不区分 SDK / API。流程：组装宏 → 替换 URL 占位符 → GET。URL 来自配置接口的 `monitorLinks`。

REM 签名：使用配置接口返回的 `token`，对含 `__REM_SIGN__` 的 URL，按 query 中 `adpid/app_version/cid/forward_source/price/puid/request_id`（缺失跳过）字母序拼接，尾部直接拼 token，MD5 小写 hex 替换。

`extra` 里也可直接传 `__XXX__` 键覆盖宏值。

公共宏（各上报类型均替换）：

- `__SW__`：屏幕物理宽度（像素，`UIScreen.main.nativeBounds`）
- `__SH__`：屏幕物理高度（像素）
- `__UA__`：WebKit User-Agent（`Lamps.start` 时预取并缓存）
- `__MAC__`：Wi‑Fi MAC（`en0`；iOS 对第三方多为占位 `02:00:00:00:00:00`）
- `__IDFA__`：广告标识符（未授权或不可用时为空）
- `__IDFV__`：Vendor 标识符（`UIDevice.identifierForVendor`；不可用时为空）
- `__APPID__`：SDK 分配的 appId（`Lamps.start` 传入的 `config.appId`）
- `__SDK_VERSION__`：SDK 版本号（与 podspec `s.version` / `Lamps.sdkVersion` 一致）
- `__PACKAGE_NAME__`：宿主 App 包名（`Bundle.main.bundleIdentifier`）
- `__NETWORK__`：网络环境（`wifi` / `2g` / `3g` / `4g` / `5g` / `unknown`）
- `__IP__`：客户端 IP（配置接口返回的 `clientIp`；未拉取成功时为空）
- `__REQUEST_ID__`：激励会话 requestId（同一次激励内 RM/WM/CM/PM/REM 共用）
- `__FORWARD_SOURCE__`：H5 传入的场景来源
- `__UNION_NAME__`：按渠道和代码位 `type` 拼接。穿山甲（`CSJ`）为 `穿山甲BD` 或 `穿山甲PD`，优量汇（`GDT`）为 `优量汇BD` 或 `优量汇PD`，汇川（`NOAH`）为 `汇川SDK`，Taku（`TAKU`）为 `TakuSDK`

## 用户信息

媒体在用户登录、资料变更、退出登录时同步给 SDK。三个字段都是字符串：用户 ID、昵称、头像地址。

```swift
let user = LampsUserInfo()
user.userId = "123"
user.nickname = "昵称"
user.avatar = "https://example.com/avatar.png"
Lamps.setUserInfo(user)   // 覆盖上一次
Lamps.clearUserInfo()     // 退出登录
```

`setUserInfo` 会拷贝入参，调用后修改原对象不会再生效。未调用或已清除时，`bridgeReady` 的 `uid` / `nickname` / `avatar` 为空串。`userId` 非空时，发往 `www.lampsgame.com` 与 `lamps-api.hoorahgo.com` 的 SDK 请求会带 `L-UID`。用户信息不会写入磁盘。

## Bridge

Bridge 挂在 `LampsWebView` 内部，**不作为宿主 Native API 开放**（不能 `addHandler` / `send`）。打开 `LampsWebViewController` / `LampsGameWebViewController` 或嵌入 `LampsWebView` 后，H5 即可调用内置方法。

Native 只监听 `window.webkit.messageHandlers.chatMessage`，不注入 JS。H5 自行实现封装。

消息格式：

```js
window.webkit.messageHandlers.chatMessage.postMessage({
  method: 'ping',
  data: { from: 'h5' },
  id: 'cb_1'
})
```

内置方法：

- `ping`
- `lamps.common.bridgeReady`
- `lamps.ui.pageclose`
- `lamps.common.statusBar`
- `lamps.common.reload`
- `lamps.ui.setWebViewWidthLimit`
- `lamps.ad.showRewardedVideo`
- `lamps.common.request`
- `lamps.common.track`
- `lamps.game.open`
- `lamps.game.actionBar`
- `lamps.thirdPartyPay.order`

`lamps.common.bridgeReady` 成功回调带回客户端参数。与本次相关的字段：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `cid` | string | 配置接口 `data.cid`。未下发时为空串 |
| `uid` | string | `LampsUserInfo.userId`。未传入或已 `clearUserInfo` 时为空串 |
| `nickname` | string | 昵称 |
| `avatar` | string | 头像地址 |
| `payChannels` | string[] | 当前可用支付渠道。未接支付模块为 `[]`；支付宝为 `alipay`，微信为 `wxpay` |

同一份客户端参数也会放进 `lamps.common.track` 的上报 body。`payChannels` 只在 `bridgeReady` 里。

Native 主动调 H5 会执行（H5 需实现 `window.HoorahBridge._handle_`）：

```js
window.HoorahBridge._handle_(method, data, successcb, errorcb)
```

Native → H5 事件：

- `lamps.common.onnightmodechange`

### 激励视频 Bridge

H5 调用 `hra.ad.showRewardedVideo` 一次，客户端完成 load → 竞价 → show。忙态由 `LampsRewardVideoManager` 处理。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `forward_source` | string | 否 | 场景来源，写入监测 `__FORWARD_SOURCE__` |

```json
{ "forward_source": "h5_game" }
```

生命周期全部通过 Native → H5 `hoorah.ad.rewardedVideoStatus` 回调，用 `callbackName` 区分（如 `loadSuccess` → `onLoadSuccess`）：

```json
{ "callbackName": "onLoadSuccess" }
```

`onClose` 额外带本次是否已发奖。`true` 表示关闭前已经收到发奖，`false` 表示未发奖：

```json
{ "callbackName": "onClose", "rewardStatus": true }
```

失败时带 `data.errCode` / `data.errMsg`，例如全部 SDK 加载失败：

```json
{
  "callbackName": "onLoadError",
  "data": {
    "errCode": 2009,
    "errMsg": "all reward ad SDKs failed to load"
  }
}
```

### 通用 HTTP Bridge

H5 调用 `lamps.common.request`，由客户端 `URLSession` 发 GET / POST，不走 WebView JS 网络。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `url` | string | 是 | 完整 `http(s)` URL |
| `method` | string | 是 | `get` 或 `post`（大小写不敏感） |
| `data` | object | 否 | GET 拼到 query；POST 按 `Content-Type` 编成 JSON 或 form body |
| `header` | object | 否 | 请求头。`Content-Type` 忽略大小写；`Referer` 不发送 |

```json
{
  "url": "https://api.example.com/v1/data",
  "method": "get",
  "data": { "page": "1", "size": "20" },
  "header": {
    "Content-Type": "application/json",
    "Authorization": "Bearer xxx"
  }
}
```

成功时通过本次 invoke 回调返回：

```json
{
  "msg": "",
  "data": {
    "status": 200,
    "statusText": "ok",
    "data": "<URL-encoded response body>"
  }
}
```

`data.data` 已按 `encodeURIComponent` 规则编码，H5 用 `decodeURIComponent` 还原。参数非法或网络失败走 error 回调，`msg` 为原因。

### 性能/事件上报 Bridge

H5 调用 `lamps.common.track`，Native 对入参 `url` 直接发 GET，不改写地址。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `url` | string | 是 | 完整上报 `http(s)` URL |
| `type` | string | 否 | 预留，暂无业务含义，Native 不使用 |

```json
{
  "type": "page_load",
  "url": "https://example.com/page"
}
```

收到合法 `url` 后发起 GET，完成后通过本次 invoke 回调：成功 `{ "msg": "" }`，失败 `{ "msg": "原因" }`（含非法 url、网络错误、非 2xx）。

### 关闭 H5 页 Bridge

H5 调用 `lamps.ui.pageclose`，客户端关闭当前容器：模态则 `dismiss`，否则 `pop`。无入参。

`LampsWebViewController` / `LampsGameWebViewController` 已接好关闭。若宿主自己嵌入 `LampsWebView`，需设置 `closeHandler`：

```swift
webView.closeHandler = { /* 关闭页面 */ }
```

成功 `{ "msg": "success" }`；找不到可关闭容器走 error 回调。

### 刷新当前页 Bridge

H5 调用 `lamps.common.reload`，客户端对当前 WebView 执行 `reload()`。重新加载当前 URL，不改地址，也不新增历史记录。无入参。游戏中心、游戏页和普通活动页都可以调。

成功 `{ "msg": "success" }`；找不到 WebView 走 error 回调。

### WebView 可选限宽（Duo）

H5 调用 `lamps.ui.setWebViewWidthLimit` 设置当前 WebView 的限宽开关。SDK 自行识别环境，宿主无需接入 Duo 库。

```js
window.webkit.messageHandlers.chatMessage.postMessage({
  method: 'lamps.ui.setWebViewWidthLimit',
  data: { enabled: true },
  id: 'width_limit_1'
})
```

- `enabled` 必填，仅接受 JSON boolean；`false` 关闭，`true` 开启。缺失、数字或字符串返回 `{ "success": false, "msg": "enabled 必须为 boolean" }`，保留原值。
- 默认关闭，填满原有内容区域。开启后，仅在确认 Duo 内屏且**所属窗口宽大于高**时生效：宽度为 `min(原内容容器宽度, 所属窗口宽度 × 0.57)`，在容器内水平居中。内屏竖向、外屏、普通设备、iOS 27.1 以下或环境未知均保持全宽。
- 成功回调 `{ "msg": "success" }` 表示开关已保存；不代表当前姿态触发了限宽，也不代表网页已完成重排。回调沿用本 SDK 现有 `id` 协议。
- 设置仅影响当前容器，刷新、游戏重新开始、SPA 路由及同 WebView 的文档跳转均保留；关闭容器后重新创建默认关闭。进入其他独立游戏页不会继承。
- 支持独立/内嵌游戏中心、游戏页及普通活动页。游戏的更多/关闭菜单仍在整页范围拖拽、吸边；原生失败页随 WebView 区域布局。
- 尺寸与环境变化只调整约束，不重建或重新加载网页，也不派发自定义 resize bridge。H5 按浏览器正常 viewport 变化处理布局。
- 顶部、底部及状态栏沉浸式规则保持现有行为；内嵌模式由宿主负责容器外安全区，SDK 不重复扣除。

SDK 在容器布局或挂窗时，通过 `container.window` 查询 iOS 27.1+ 的 `.division` 保留区域（包括 inactive 区域，覆盖设备铺平的情况）。未挂窗或系统未返回区域时保持全宽，等下次布局重算；不创建探测视图，也不按机型尺寸猜测。SDK 不依赖 HPUI/HPPublicBase，Duo 检测需使用包含该 API 的 Swift 6.4+ 工具链构建；旧编译器构建时仍接受开关但保持全宽，运行最低版本仍为 iOS 12。

本地验证：打开 `LampsSDK-Example`，从 Demo 首页进入「Bridge 测试」再点「限宽测试」。测试页显示 Bridge 回包和 H5 viewport 宽度；在外屏或内屏竖向开启后，不重新发消息，切到内屏横向观察宽度变化。

### 状态栏 Bridge

H5 调用 `lamps.common.statusBar`，控制状态栏显隐、沉浸式布局、背景色和文字颜色。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `showStatusBar` | boolean | 否 | `true` 显示系统状态栏；`false` 隐藏。默认 `true` |
| `statusBarImmersive` | boolean | 否 | `true` 沉浸式，WebView 从屏幕顶部布局；`false` 从状态栏下方开始。默认 `true` |
| `backgroundColor` | string | 否 | 状态栏区域背景色（iOS 状态栏本身无颜色，设置的是容器背景），hex，如 `#FFFFFF` / `#AARRGGBB` |
| `statusBarFontStyle` | number | 否 | `0` 浅色；`1` 深色。默认 `1` |

```json
{
  "showStatusBar": true,
  "statusBarImmersive": true,
  "backgroundColor": "#FFFFFF",
  "statusBarFontStyle": 1
}
```

未传的布尔 / 字号字段按上表默认值生效；`backgroundColor` 未传或非法则不改容器背景。成功 `{ "msg": "success" }`；找不到 `LampsWebViewController` 容器走 error 回调。

### 打开游戏页 Bridge

游戏中心仍走 `LampsWebViewController` / `makeGameCenterView()`。从中心跳进具体游戏时，H5 调用 `lamps.game.open`，客户端打开 `LampsGameWebViewController`。悬浮操作栏默认隐藏。

- `showGameCenter` / `presentGameCenter`：有导航栈则 `push`，否则全屏 `present`。
- `makeGameCenterView`：全屏 present 到 SDK 自有导航容器，不进入宿主导航栈，避免宿主侧滑手势介入。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `url` | string | 是 | 完整游戏页 `http(s)` URL |

```json
{ "url": "https://example.com/game?appid=xxx" }
```

成功 `{ "msg": "success" }`；`url` 非法或找不到宿主页面走 error 回调。

### 游戏页操作栏 Bridge

游戏页悬浮操作栏（更多 / 关闭）默认隐藏。H5 调用 `lamps.game.actionBar` 显示或隐藏，只对 `LampsGameWebViewController` 生效。需要原生退出、重开时传 `visible: true`。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `visible` | boolean | 是 | `true` 显示操作栏，`false` 隐藏。只接受 boolean，字符串、数字或 `null` 都按参数错误返回 |

```json
{ "visible": false }
```

成功 `{ "msg": "success" }`。`visible` 不是 boolean 时 error 为 `{ "msg": "visible 必须为 boolean" }`，保持原显隐。当前容器不是游戏页时 error 为 `{ "msg": "只对游戏页生效" }`。

### 日夜间变化 Bridge

接入方自有日夜间（不跟系统 Dark Mode）变化时，对 `makeGameCenterView()` 返回的 `LampsGameCenterView` 调用 `updateDayNightMode`。SDK 更新内存中的日夜间，并 Native → H5 派发 `lamps.common.onnightmodechange`，无需重建视图。

参数 `data`：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `night` | number | `1` 夜间，`0` 日间。与 `lamps.common.bridgeReady` 的 `night` 一致 |

```json
{ "night": 1 }
```

H5 尚未 `bridgeReady` 时这次事件可能丢失；随后 `bridgeReady` 会带回最新 `night`。与当前值相同则不重复通知。

```swift
gameView.updateDayNightMode(.night)
```

### 支付宝支付 Bridge

H5 调用 `lamps.thirdPartyPay.order`。入参对齐虎扑 `hupu.thirdPartyPay.order` 的支付宝渠道。Core 不含支付编排，也不链接支付宝。宿主已有 `AlipaySDK` 时再打开 `LampsSDK/AlipayAdapter`，它会带上 `LampsSDK/Pay`，Adapter 里直接调用 `AlipaySDK`。只接 Core 时，支付 Bridge 不会注册，`bridgeReady.payChannels` 为 `[]`。

源码里是 `import AlipaySDK`。支付宝 framework 自身没有 module map，Adapter 补了一份同名 module（`AlipayAdapter/Module`）。这份目录不参与编译，podspec 用 `preserve_paths` 留在沙盒里：`:path` 开发库本来就保留原目录；从 `:git` 或中心仓安装时，CocoaPods 会删掉未声明文件，少了它就会报 `No such module 'AlipaySDK'`。`AlipaySDK-iOS` 按 CocoaPods 默认路径挂到 `FRAMEWORK_SEARCH_PATHS`。`LampsSDK/AlipayAdapter` 不会自己拉 `AlipaySDK-iOS`。宿主还要让 `LampsSDK` 依赖已有的支付宝 target，保证 xcframework 先展开再编译。

二进制由 `LampsPay.podspec`、`LampsAlipayAdapter.podspec` 单独出包。`LampsPay.xcframework` 负责支付 Bridge 和回跳分发；AlipayAdapter 编译期依赖 `AlipaySDK-iOS` 15.8.16，xcframework 不内嵌支付宝。宿主运行时仍使用自己的 `AlipaySDK`，并同时链接 `LampsPay.xcframework`。

`lamps.common.bridgeReady` 额外带回 `supportedBridges`：字符串数组，表示当前客户端实际可用的 Bridge。第一版只收录支付；`AlipayAdapter` 或 `WeChatAdapter` 已注册时包含 `lamps.thirdPartyPay.order`，都未接入时为空数组。这个字段只在 `bridgeReady` 里，不进 `lamps.common.track`。

同一回调还带回 `payChannels`：字符串数组，表示当前可用的支付渠道，方便 H5 在调支付前展示入口。未接支付模块时为 `[]`；只接支付宝为 `["alipay"]`；只接微信为 `["wxpay"]`；两个都接为 `["alipay", "wxpay"]`。下单时微信渠道传 `channel: "wxpay"`。这个字段只在 `bridgeReady` 里。

回跳 Scheme 由宿主在 `LampsSDKConfig.alipayURLScheme` 设置，每个 App 使用自己的值。同一个字符串写入 Info.plist 的 `CFBundleURLSchemes`，不要带 `://`。`Lamps.alipayURLScheme` 读取最近一次 `start` 的这个值；未设置时为空，发起支付会失败。

支付宝 App 支付完成后会跳回 `{alipayURLScheme}://safepay/...`。宿主收到 URL 后直接交给 SDK，不用判断 Scheme：

```swift
func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
) -> Bool {
    if Lamps.handleOpenURL(url) { return true }
    return false
}

func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    for context in URLContexts where Lamps.handleOpenURL(context.url) {
        return
    }
}
```

`handleOpenURL` 仅在 Scheme 为本次支付使用的 `alipayURLScheme`、`url.host` 为 `safepay`，且有进行中的 Lamps 支付时返回 `true`，并用空的 standbyCallback 把结果交回本次 Bridge。返回 `false` 时继续走宿主自己的跳转，包括宿主自己的支付宝支付。未配置 Scheme 时，error 回调 `status` 为 `fail`，`detail.msg` 为 `未配置支付宝回跳 Scheme`。

入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `channel` | string | 是 | `alipay` 或 `wxpay` |
| `orderInfo` | string | 是 | 支付宝订单串 |

```json
{
  "channel": "alipay",
  "orderInfo": "app_id=..."
}
```

支付宝和微信回包结构相同：`channel` 仍为渠道名，`status` 为原来的 `success` / `cancel` / `fail`，`detail.code` 为渠道原始状态码，`detail.msg` 为渠道原始说明。

支付宝 `resultStatus` 为 `9000` 走成功回调，其余走 error 回调。`detail.code` 为 `resultStatus`，`detail.msg` 为 `memo`：

| `resultStatus` | 回调 | `status` |
| --- | --- | --- |
| `9000` | success | `success` |
| `6001` | error | `cancel` |
| 其它 | error | `fail` |

成功示例：

```json
{
  "channel": "alipay",
  "status": "success",
  "detail": {
    "code": "9000",
    "msg": ""
  }
}
```

参数不合法、未配置 `alipayURLScheme`，或未接入 `AlipayAdapter` 时，error 回调 `status` 为 `fail`，`detail.code` 为空，`detail.msg` 为原因，例如 `未配置支付宝回跳 Scheme`、`宿主未集成支付宝 SDK`。缺少 `channel` 时 `channel` 为空串。

### 微信支付 Bridge

同一方法 `lamps.thirdPartyPay.order`，`channel` 为 `wxpay`。入参对齐虎扑 `hupu.thirdPartyPay.order` 的微信渠道。Core 不含支付编排，也不链接微信。宿主已有微信 SDK 时再打开 `LampsSDK/WeChatAdapter`，它会带上 `LampsSDK/Pay`。虎扑的微信 SDK 在 `SNS/SocialKit/weChat`（`libWeChatSDK.a` + `WXApi.h`），Adapter 不另拉一份。三方 App 接入步骤见 [`docs/WeChatAdapter接入.md`](docs/WeChatAdapter接入.md)。

源码里是 `import WeChatSDK`。SNS 里的静态库没有 module map，Adapter 补了一份同名 module（`WeChatAdapter/Module`）。podspec 用 `preserve_paths` 留在沙盒里，并把虎扑头文件目录挂到 `HEADER_SEARCH_PATHS`：`${PODS_ROOT}/SNS/SocialKit/weChat`、`${PODS_ROOT}/Headers/Public/SNS`。SDK 放在别处时要自行改路径。本地编虎扑工程时，还要把这些路径挂到 `LampsSDK` target。

二进制由 `LampsWeChatAdapter.podspec` 单独出包，编译期依赖 `WechatOpenSDK-XCFramework` 2.1.0（`.a` 版 `WechatOpenSDK` 排除模拟器 arm64，不能用来出模拟器包），xcframework 不内嵌微信。宿主运行时仍使用自己的微信 SDK，并同时链接 `LampsPay.xcframework`。

Universal Link 由宿主在 `LampsSDKConfig.wechatUniversalLink` 设置，每个 App 使用自己的值，并登记到微信开放平台和 Associated Domains。`Lamps.wechatUniversalLink` 读取最近一次 `start` 的这个值；未设置时为空，发起支付会失败。URL Scheme 使用本次订单的微信 AppID。`LSApplicationQueriesSchemes` 需要包含 `weixin`、`weixinULAPI`、`weixinURLParamsAPI`。

微信支付回跳可能走 URL，也可能走 Universal Link。宿主先交给 SDK，返回 `false` 再处理自己的微信分享、登录或支付：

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
```

`handleOpenURL` / `handleOpenUniversalLink` 仅在有进行中的 Lamps 微信支付，且微信 SDK 接住这次回跳时返回 `true`。没有进行中的支付时返回 `false`，避免抢走宿主自己的微信回调。

`wxpay` 入参 `data`：

| 字段 | 类型 | 必填 | 说明 |
| --- | --- | --- | --- |
| `channel` | string | 是 | `wxpay` |
| `backInfo` | object | 是 | 微信下单参数 |
| `backInfo.appid` | string | 是 | 微信 AppID |
| `backInfo.partnerid` | string | 是 | 商户号 |
| `backInfo.prepayid` | string | 是 | 预支付单号 |
| `backInfo.package` | string | 是 | 固定为 `Sign=WXPay` |
| `backInfo.noncestr` | string | 是 | 随机串 |
| `backInfo.timestamp` | string / number | 是 | 秒级时间戳 |
| `backInfo.sign` | string | 是 | 签名 |

```json
{
  "channel": "wxpay",
  "backInfo": {
    "appid": "wx...",
    "partnerid": "...",
    "prepayid": "...",
    "package": "Sign=WXPay",
    "noncestr": "...",
    "timestamp": "1412000000",
    "sign": "..."
  }
}
```

微信 `errCode` 为 `0` 走成功回调，其余走 error 回调。`detail.code` 为 `errCode` 的字符串，`detail.msg` 为 `errStr`：

| `errCode` | 回调 | `status` |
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

参数不合法、未配置 `wechatUniversalLink`、未安装微信，或未接入 `WeChatAdapter` 时，error 回调 `status` 为 `fail`，`detail.code` 为空，`detail.msg` 为原因，例如 `未配置微信 Universal Link`、`未安装微信`、`宿主未集成微信 SDK`。

## 手动 Framework（xcframework）集成

### 出包

```bash
DEVELOPER_DIR=/Applications/Xcode26.app/Contents/Developer ./scripts/build_xcframeworks.sh
# 产物：build/xcframeworks/LampsSDK-iOS-1.0.6.1/
```

产出 9 个包：`LampsSDK`（Core）+ `LampsPay` + 穿山甲 / 优量汇 / 汇川 / Taku Adapter + `LampsAlipayAdapter` + `LampsWeChatAdapter` + `LampsDevTools`，以及可选 `ThirdParty/`（补宿主缺失的广告 SDK）。支付宝、微信不进 `ThirdParty`，宿主自备对应 SDK。Taku 出包依赖的 `AnyThinkiOS` 版本以 `Distribution/Podfile.lock` 为准。

详细接入（无 / 全有 / 只有部分广告 SDK）见 [scripts/FRAMEWORK_INTEGRATION.md](scripts/FRAMEWORK_INTEGRATION.md)。

### 原则（与 Pod Subspec 对齐）

- 必选：`LampsSDK.xcframework`
- 按渠道选 Adapter；缺哪家广告 SDK 就补 `ThirdParty` 里哪家；已有则只加 Adapter
- `Other Linker Flags` 加 `-ObjC`
- 不要打「含全部 Adapter 的单一静态大包」给所有宿主

| Pod | Framework |
| --- | --- |
| `LampsSDK/Core` | `LampsSDK.xcframework` |
| `LampsSDK/Pay` | `LampsPay.xcframework` |
| `LampsSDK/CSJAdapter` | `Adapters/LampsCSJAdapter.xcframework` |
| `LampsSDK/CSJ` | Adapter + `ThirdParty/Ads-CN` |
| `LampsSDK/GDTAdapter` | `Adapters/LampsGDTAdapter.xcframework` |
| `LampsSDK/GDT` | Adapter + `ThirdParty/GDTMobSDK` |
| `LampsSDK/NoahAdapter` | `Adapters/LampsNoahAdapter.xcframework` |
| `LampsSDK/Noah` | Adapter + `ThirdParty/Noah` |
| `LampsSDK/TakuAdapter` | `Adapters/LampsTakuAdapter.xcframework`（宿主自备 AnyThinkiOS） |
| `LampsSDK/Taku` | Adapter + `ThirdParty/AnyThinkiOS` |
| `LampsSDK/AlipayAdapter` | `LampsPay.xcframework` + `Adapters/LampsAlipayAdapter.xcframework`（宿主自备 AlipaySDK） |
| `LampsSDK/WeChatAdapter` | `LampsPay.xcframework` + `Adapters/LampsWeChatAdapter.xcframework`（宿主自备微信 SDK） |
