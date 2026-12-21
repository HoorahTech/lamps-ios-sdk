import Foundation

/// 日夜间。
@objc public enum LampsDayNightMode: Int {
    case day
    case night
}

/// 初始化参数。在调用 `Lamps.start` 之前设置。
@objcMembers
public final class LampsSDKConfig: NSObject, NSCopying {
    /// 分配给宿主 App 的应用 ID，必填。
    public var appId: String = ""
    /// 支付宝支付回跳 Scheme。与本包 Info.plist 的 `CFBundleURLSchemes` 保持一致，不要带 `://`。
    ///
    /// 每个宿主使用自己的值。未设置时不影响启动，发起支付宝支付会失败。
    public var alipayURLScheme: String = ""
    /// 微信支付 Universal Link。与微信开放平台、Associated Domains 中登记的值保持一致。
    ///
    /// 每个宿主使用自己的值。未设置时不影响启动，发起微信支付会失败。
    public var wechatUniversalLink: String = ""
    /// 日夜间，默认日间。打开游戏中心时未传 `LampsGameCenterConfig` 则用该值。
    public var dayNightMode: LampsDayNightMode = .day
    /// 是否打印 `[LampsSDK]` 调试日志。正式包请保持关闭。
    public var debugLogEnabled: Bool = false
    /// 用户画像。Config 请求会带上这个字符串数组。默认空数组。
    ///
    /// `Lamps.start` 会拷贝配置，之后改这个属性不会生效。请改用 `Lamps.refreshUserPortraits`。
    public var userPortraits: [String] = []

    // MARK: - 三方广告 SDK 初始化开关（由 Lamps 在 start 时写入各家 SDK）

    /// 是否开启个性化推荐广告，默认开启。
    public var personalizedRecommendEnabled: Bool = false
    /// 是否开启摇一摇类互动广告，默认开启。
    public var shakeAdsEnabled: Bool = false
    /// 是否允许广告 SDK 使用定位，默认关闭。
    public var allowLocation: Bool = false

    // MARK: - 是否由 Lamps 初始化对应广告 SDK（默认都需要）

    /// 是否由 Lamps 初始化穿山甲。默认需要。宿主自行初始化时设为 `false`。
    public var initializeCSJEnabled: Bool = true
    /// 是否由 Lamps 初始化优量汇。默认需要。宿主自行初始化时设为 `false`。
    public var initializeYlhEnabled: Bool = true
    /// 是否由 Lamps 初始化汇川。默认需要。宿主自行初始化时设为 `false`。
    public var initializeNoahEnabled: Bool = true
    /// 是否由 Lamps 初始化 Taku。默认需要。宿主自行初始化时设为 `false`。
    public var initializeTakuEnabled: Bool = true

    public func copy(with zone: NSZone? = nil) -> Any {
        let config = LampsSDKConfig()
        config.appId = appId
        config.alipayURLScheme = alipayURLScheme
        config.wechatUniversalLink = wechatUniversalLink
        config.dayNightMode = dayNightMode
        config.debugLogEnabled = debugLogEnabled
        config.userPortraits = userPortraits
        config.personalizedRecommendEnabled = personalizedRecommendEnabled
        config.shakeAdsEnabled = shakeAdsEnabled
        config.allowLocation = allowLocation
        config.initializeCSJEnabled = initializeCSJEnabled
        config.initializeYlhEnabled = initializeYlhEnabled
        config.initializeNoahEnabled = initializeNoahEnabled
        config.initializeTakuEnabled = initializeTakuEnabled
        return config
    }
}

extension LampsDayNightMode {
    /// H5 `night` 字段：日间 `0`，夜间 `1`。
    var bridgeNightValue: Int {
        switch self {
        case .day:
            return 0
        case .night:
            return 1
        }
    }

    var logName: String {
        switch self {
        case .day:
            return "day"
        case .night:
            return "night"
        }
    }
}
