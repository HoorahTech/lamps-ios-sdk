#if LampsPAY_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
#endif

import Foundation

/// 微信支付下单参数。字段对齐虎扑 `hupu.thirdPartyPay.order` 的 `weixin.backInfo`。
@_spi(LampsAdapter)
public struct LampsWeChatPayRequest {
    public var appId: String
    public var partnerId: String
    public var prepayId: String
    public var packageValue: String
    public var nonceStr: String
    public var timeStamp: UInt32
    public var sign: String

    public init(
        appId: String,
        partnerId: String,
        prepayId: String,
        packageValue: String,
        nonceStr: String,
        timeStamp: UInt32,
        sign: String
    ) {
        self.appId = appId
        self.partnerId = partnerId
        self.prepayId = prepayId
        self.packageValue = packageValue
        self.nonceStr = nonceStr
        self.timeStamp = timeStamp
        self.sign = sign
    }
}

/// 微信支付结果。Adapter 回给 Core，由 Bridge 映射成 H5 回调。
@_spi(LampsAdapter)
public struct LampsWeChatPayOutcome {
    public var errCode: Int
    public var errStr: String
    public var message: String

    public init(errCode: Int, errStr: String, message: String) {
        self.errCode = errCode
        self.errStr = errStr
        self.message = message
    }
}

/// 微信支付实现。仅 `WeChatAdapter` 注册，Core 不链接微信 SDK。
@_spi(LampsAdapter)
public protocol LampsWeChatPaying: AnyObject {
    func pay(
        request: LampsWeChatPayRequest,
        universalLink: String,
        completion: @escaping (LampsWeChatPayOutcome) -> Void
    ) -> Bool
    func handleOpenURL(_ url: URL) -> Bool
    func handleOpenUniversalLink(_ userActivity: NSUserActivity) -> Bool
}

/// Core 侧微信支付入口。没有 Adapter 注册时，Bridge 直接失败。
@_spi(LampsAdapter)
public enum LampsWeChatPay {
    typealias Outcome = LampsWeChatPayOutcome
    typealias Request = LampsWeChatPayRequest

    private static let lock = NSLock()
    private static var payer: LampsWeChatPaying?

    public static func register(_ payer: LampsWeChatPaying) {
        lock.lock()
        self.payer = payer
        lock.unlock()
        LampsSDKLog.debug("wechat adapter registered")
    }

    static var isAvailable: Bool {
        lock.lock()
        defer { lock.unlock() }
        return payer != nil
    }

    @discardableResult
    static func pay(
        request: Request,
        universalLink: String,
        completion: @escaping (Outcome) -> Void
    ) -> Bool {
        guard let payer = current() else { return false }
        return payer.pay(request: request, universalLink: universalLink, completion: completion)
    }

    static func handleOpenURL(_ url: URL) -> Bool {
        current()?.handleOpenURL(url) ?? false
    }

    static func handleOpenUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        current()?.handleOpenUniversalLink(userActivity) ?? false
    }

    private static func current() -> LampsWeChatPaying? {
        lock.lock()
        defer { lock.unlock() }
        return payer
    }
}
