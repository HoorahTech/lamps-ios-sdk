#if LampsADAPTER_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
@_spi(LampsAdapter) import LampsPay
#endif

import Foundation
// 编进 LampsSDK 模块。普通 import 会写进 swiftinterface，下游 import LampsSDK 时必须能找到 AlipaySDK。
// 支付宝 framework 没有 module map，这份搜索路径只挂在 LampsSDK target 上，所以必须藏进实现。
@_implementationOnly import AlipaySDK

/// 直接调用宿主已链接的支付宝 SDK。本文件只在 `AlipayAdapter` 中编译。
final class LampsAlipaySDKPay: LampsAlipayPaying {
    static let shared = LampsAlipaySDKPay()

    private var completion: ((LampsAlipayPayOutcome) -> Void)?
    /// 本次 `payOrder` 使用的回跳 Scheme。回跳只认这个值，避免中途改配置后对不上。
    private var callbackScheme: String?

    func pay(
        order: String,
        scheme: String,
        completion: @escaping (LampsAlipayPayOutcome) -> Void
    ) -> Bool {
        guard let service = AlipaySDK.defaultService() else {
            LampsSDKLog.debug("alipay pay unavailable: defaultService nil")
            return false
        }
        self.completion = completion
        self.callbackScheme = scheme
        LampsSDKLog.debug("alipay pay scheme=\(scheme) orderLen=\(order.count)")
        service.payOrder(order, fromScheme: scheme) { [weak self] result in
            let outcome = LampsAlipaySDKPay.outcome(from: result)
            DispatchQueue.main.async {
                self?.finish(outcome)
            }
        }
        return true
    }

    func handleOpenURL(_ url: URL) -> Bool {
        guard isLampsPayCallback(url), completion != nil, let service = AlipaySDK.defaultService() else {
            return false
        }
        // standbyCallback 传空，支付宝才会回到 payOrder 的 callback。
        service.processOrder(withPaymentResult: url, standbyCallback: nil)
        LampsSDKLog.debug("alipay openURL safepay")
        return true
    }

    private func finish(_ outcome: LampsAlipayPayOutcome) {
        guard let current = completion else { return }
        completion = nil
        callbackScheme = nil
        LampsSDKLog.debug(
            "alipay result status=\(outcome.resultStatus) memoLen=\(outcome.memo.count)"
        )
        current(outcome)
    }

    /// 只认本次支付传入的 Scheme。宿主自己的 Scheme，以及其它 App 的回跳，在这里直接放过。
    private func isLampsPayCallback(_ url: URL) -> Bool {
        guard let callbackScheme, !callbackScheme.isEmpty else { return false }
        return url.scheme?.caseInsensitiveCompare(callbackScheme) == .orderedSame
            && url.host?.caseInsensitiveCompare("safepay") == .orderedSame
    }

    private static func outcome(from result: [AnyHashable: Any]?) -> LampsAlipayPayOutcome {
        LampsAlipayPayOutcome(
            resultStatus: text(result, key: "resultStatus"),
            result: text(result, key: "result"),
            memo: text(result, key: "memo"),
            message: ""
        )
    }

    private static func text(_ result: [AnyHashable: Any]?, key: String) -> String {
        guard let value = result?[key] else { return "" }
        if let text = value as? String {
            return text
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return ""
    }
}

@objc(LampsAlipayPayRegistrar)
final class LampsAlipayPayRegistrar: NSObject, LampsPluginRegistering {
    private static let lock = NSLock()
    private static var didRegister = false

    @objc static func registerIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !didRegister else { return }
        didRegister = true
        LampsAlipayPay.register(LampsAlipaySDKPay.shared)
    }
}
