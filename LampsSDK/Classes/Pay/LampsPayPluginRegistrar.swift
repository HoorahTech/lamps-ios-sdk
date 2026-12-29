#if LampsPAY_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
#endif

import Foundation

/// Pay 模块启动时向 Core 注册支付 Bridge、回跳和 `bridgeReady` 字段。
@objc(LampsPayPluginRegistrar)
final class LampsPayPluginRegistrar: NSObject, LampsPluginRegistering {
    private static let lock = NSLock()
    private static var didRegister = false

    @objc static func registerIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !didRegister else { return }
        didRegister = true

        LampsPluginCenter.registerBridgeHandlerFactory {
            LampsPayBridgeHandler()
        }
        LampsPluginCenter.registerOpenURLHandler { url in
            if LampsAlipayPay.handleOpenURL(url) {
                return true
            }
            return LampsWeChatPay.handleOpenURL(url)
        }
        LampsPluginCenter.registerOpenUniversalLinkHandler { userActivity in
            LampsWeChatPay.handleOpenUniversalLink(userActivity)
        }
        LampsPluginCenter.registerReadyInfoProvider {
            var payChannels: [String] = []
            if LampsAlipayPay.isAvailable {
                payChannels.append("alipay")
            }
            if LampsWeChatPay.isAvailable {
                payChannels.append("wxpay")
            }
            var bridges: [String] = []
            if !payChannels.isEmpty {
                bridges.append(LampsPayBridgeHandler.orderMethod)
            }
            return [
                "payChannels": payChannels,
                "supportedBridges": bridges
            ]
        }
        LampsSDKLog.debug("pay plugin registered")
    }
}
