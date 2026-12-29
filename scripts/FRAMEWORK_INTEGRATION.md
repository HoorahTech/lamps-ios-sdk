# LampsSDK 手动 Framework（xcframework）集成说明

## 产物结构

```text
LampsSDK-iOS-x.y.z/
  LampsSDK.xcframework              # Core，必选
  LampsPay.xcframework              # 支付编排，仅支付宿主需要
  LampsSDKResources.bundle          # Core 图片资源，必选（静态库不会从 xcframework 里带出）
  Adapters/
    LampsCSJAdapter.xcframework
    LampsGDTAdapter.xcframework
    LampsNoahAdapter.xcframework
    LampsTakuAdapter.xcframework
    LampsAlipayAdapter.xcframework
    LampsWeChatAdapter.xcframework
  DevTools/
    LampsDevTools.xcframework       # 可选调试页
  ThirdParty/                       # 仅补「宿主没有」的渠道
    Ads-CN/ ...
    GDTMobSDK/ ...
    Noah/ ...
    AnyThinkiOS/ ...              # Taku，版本见 Distribution/Podfile.lock
  VERSIONS.txt
```

## 公共配置

1. 将需要的 `.xcframework` 拖入工程，勾选 **Embed & Sign**（静态库场景按团队惯例，至少保证 Link）
2. 将 `LampsSDKResources.bundle` 拖入工程，并加入目标的 **Copy Bundle Resources**（游戏菜单图标依赖此 bundle）
3. `Other Linker Flags` 增加 `-ObjC`（保证 Adapter 内 OC `+load` 注册生效）
4. Swift：`import LampsSDK`，入口 `Lamps.start(config:completion:)`
5. 需要激励时，再按渠道链接对应 Adapter 模块（`import LampsCSJAdapter` 等通常不必，注册靠 `+load`）
6. 需要调试页时，链 `DevTools/LampsDevTools.xcframework`，并保证宿主已有 `GDTDevToolSDK` / `BUAdTestMeasurement`（或 Debug 依赖）；入口 `LampsDevTools.present(from:)`

## 按渠道组合（无 / 全有 / 只有部分）

对每个渠道独立判断：

| 渠道需求 | 宿主已有该广告 SDK | 操作 |
| --- | --- | --- |
| 不需要 | — | 不链该 Adapter |
| 需要 | 是 | 只链 `Adapters/Lamps*Adapter.xcframework` |
| 需要 | 否 | 链 Adapter + `ThirdParty` 对应目录 |

### 示例 A：三家都没有，只要穿山甲 + 优量汇

- `LampsSDK.xcframework`
- `LampsCSJAdapter` + ThirdParty/Ads-CN
- `LampsGDTAdapter` + ThirdParty/GDTMobSDK

### 示例 B：已有穿山甲与优量汇，没有汇川

- `LampsSDK.xcframework`
- `LampsCSJAdapter`、`LampsGDTAdapter`（不拖 ThirdParty 里对应广告包）
- 若还要汇川：`LampsNoahAdapter` + ThirdParty/Noah

### 示例 C：三家都有

- `LampsSDK.xcframework` + 三个 Adapter，**不要**再拖 ThirdParty 广告包（避免双份）

支付宝、微信不进 `ThirdParty`。需要支付 Bridge 时先链 `LampsPay.xcframework`，再链对应 Adapter：`Adapters/LampsAlipayAdapter.xcframework`（宿主已有 `AlipaySDK`）、`Adapters/LampsWeChatAdapter.xcframework`（宿主已有微信 SDK，虎扑为 SNS 里的 `libWeChatSDK.a`）。只接 Core 的宿主不要链 `LampsPay`。

## 与 CocoaPods Subspec 对照

| Pod | Framework |
| --- | --- |
| `LampsSDK/Core` | `LampsSDK.xcframework` + `LampsSDKResources.bundle` |
| `LampsSDK/Pay` | `LampsPay.xcframework` |
| `LampsSDK/CSJAdapter` | `LampsCSJAdapter.xcframework`（宿主自备 BUAdSDK） |
| `LampsSDK/CSJ` | Adapter + ThirdParty/Ads-CN |
| `LampsSDK/GDTAdapter` | `LampsGDTAdapter.xcframework` |
| `LampsSDK/GDT` | Adapter + ThirdParty/GDTMobSDK |
| `LampsSDK/NoahAdapter` | `LampsNoahAdapter.xcframework`（宿主自备 Noah） |
| `LampsSDK/Noah` | Adapter + ThirdParty/Noah |
| `LampsSDK/TakuAdapter` | `LampsTakuAdapter.xcframework`（宿主自备 AnyThinkiOS） |
| `LampsSDK/Taku` | Adapter + ThirdParty/AnyThinkiOS |
| `LampsSDK/AlipayAdapter` | `LampsPay.xcframework` + `LampsAlipayAdapter.xcframework`（宿主自备 AlipaySDK，无 ThirdParty 包） |
| `LampsSDK/WeChatAdapter` | `LampsPay.xcframework` + `LampsWeChatAdapter.xcframework`（宿主自备微信 SDK，无 ThirdParty 包） |
| `LampsSDK/DevTools` | `DevTools/LampsDevTools.xcframework`（另需调试依赖） |

## 注意

- Adapter 源码无条件 `import` 三方 SDK；`*Adapter` 场景须保证编译期能看到对应 module（post_install 挂路径，或改用 `CSJ`/`GDT`/`Noah`）。
- 预编译 Adapter 包在出包机上已编入广告调用，宿主运行时仍须提供对应广告 SDK（自有或 ThirdParty）。
- 支付宝 Adapter 出包时用 `AlipaySDK-iOS` 15.8.16 编译，xcframework 不内嵌支付宝。宿主运行时提供自己的 `AlipaySDK`。
- 微信 Adapter 出包时用 `WechatOpenSDK-XCFramework` 2.1.0 编译，xcframework 不内嵌微信。宿主运行时提供自己的微信 SDK。虎扑使用 SNS 里的 `libWeChatSDK.a`。
- 宿主已有广告 SDK 时，主版本尽量与 `VERSIONS.txt` 中出包版本一致。
- 汇川：`Noah` 与 `NoahAdapter` 不要同时再拖两份 Noah 二进制。

## 出包命令

出包工具链允许使用 **Xcode 26 / Apple Swift 6.2.x**，SDK 最低系统版本为 iOS 12.0。允许 6.2 系列的小版本，不锁定 swiftlang build 号；发布前必须用最低支持的 Swift 6.2.0 宿主验证编译、链接，版本检查本身不代表兼容验证通过。需要安装对应工具链；仅设置 Swift 5 语言模式不能使新编译器产物兼容旧编译器。

先将 `LampsSDK.podspec` 的 `use_binary` 改为 `false`，再执行（路径按本机实际安装位置调整）：

```bash
DEVELOPER_DIR=/Applications/Xcode26.app/Contents/Developer ./scripts/build_xcframeworks.sh
# 产物目录：build/xcframeworks/
```

脚本在清理产物前检查工具链和源码模式；同步 `Binary/` 前检查各 framework 的 iOS 12.0 部署目标、Mach-O 成员最低系统版本及 `.swiftinterface` 是否存在。`VERSIONS.txt` 会记录工具链信息。完成后切回 `use_binary = true`，分别在 Xcode 26 和 Xcode 27 宿主中编译、链接并验证实际使用的模块。

**现有 1.0.5～1.0.6 标签中的二进制仍由 Swift 6.4.2 编译，最低系统版本为 iOS 15.0。** 修改脚本不会修复这些已发布产物；必须用上述工具链重打全部模块，完成宿主验证后以新版本发布，不覆盖旧标签。


### Xcode 27 特性检查

当前 `LampsWebWidthLayout.hasDivision` 使用 `#if compiler(>=6.4)`：Xcode 26 / Swift 6.2 出包会移除 Duo 分隔区域检测，`lamps.ui.setWebViewWidthLimit` 仍保存开关并返回成功，但始终保持全宽。在 Xcode 27 宿主中使用该预编译包也不会恢复检测。

这是当前出包基线变更后的已知功能差异，不能把“能导入模块”当成完整功能验收。若交付要求保留 Duo 限宽，须先实现并验证兼容旧编译器的检测桥接。Xcode 27.2 的 UIKit 公共头文件提供了 Objective-C 入口 `reservedRegionsOfKind:options:` 及 `divisionRegionKind`，可作为兼容方案的依据；不得直接移除编译条件后在旧 SDK 中引用新 Swift API。

iOS 12 支持须以实际编译、链接和设备回归为准。当前 Core 58 个 Swift 文件已在本机 Swift 6.4.2 下通过 `arm64-apple-ios12.0` 类型检查；这不是 Xcode 26 构建通过，也不是 iOS 12 运行验证。发布仍需完成 Xcode 26 全量归档、Xcode 26/27 宿主集成，以及 iOS 12 的页面、Bridge、广告和支付回归。
