#if LampsPAY_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
#endif

import Foundation

typealias LampsPayBridgeCallback = ([AnyHashable: Any]) -> Void

/// 第三方支付。渠道为 `alipay` / `wxpay`。
/// 真正调支付宝在 `AlipayAdapter`，调微信在 `WeChatAdapter`。未注册对应 Adapter 时直接失败。
@objcMembers
final class LampsPayBridgeHandler: NSObject, LampsPluginBridgeHandling {
    /// H5 支付方法名。`bridgeReady.supportedBridges` 在支付宝或微信可用时带回。
    static let orderMethod = "lamps.thirdPartyPay.order"

    var supportedPluginMethods: [String] {
        [Self.orderMethod]
    }

    func handlePlugin(
        method: String,
        data: [AnyHashable: Any],
        success: LampsPayBridgeCallback?,
        error: LampsPayBridgeCallback?
    ) {
        guard method == Self.orderMethod else {
            error?(["msg": "unsupported method: \(method)"])
            return
        }

        let channel = LampsJSONValue.stringValue(data["channel"], trim: true)
        guard !channel.isEmpty else {
            fail(error, channel: "", message: "缺少 channel")
            return
        }

        switch channel.lowercased() {
        case "alipay":
            handleAlipay(data: data, success: success, error: error)
        case "wxpay":
            handleWeixin(data: data, success: success, error: error)
        default:
            fail(error, channel: channel, message: "暂不支持该支付渠道: \(channel)")
        }
    }
}

private extension LampsPayBridgeHandler {
    func handleAlipay(
        data: [AnyHashable: Any],
        success: LampsPayBridgeCallback?,
        error: LampsPayBridgeCallback?
    ) {
        let order = LampsJSONValue.stringValue(data["orderInfo"], trim: true)
        guard !order.isEmpty else {
            fail(error, channel: "alipay", message: "orderInfo 为空")
            return
        }

        let scheme = Lamps.alipayURLScheme
        guard !scheme.isEmpty else {
            fail(error, channel: "alipay", message: "未配置支付宝回跳 Scheme")
            return
        }

        guard LampsAlipayPay.isAvailable else {
            fail(error, channel: "alipay", message: "宿主未集成支付宝 SDK")
            return
        }

        let started = LampsAlipayPay.pay(order: order, scheme: scheme) { [weak self] outcome in
            self?.completeAlipay(outcome, success: success, error: error)
        }
        if !started {
            fail(error, channel: "alipay", message: "宿主未集成支付宝 SDK")
        }
    }

    func handleWeixin(
        data: [AnyHashable: Any],
        success: LampsPayBridgeCallback?,
        error: LampsPayBridgeCallback?
    ) {
        guard let backInfo = dictionary(data["backInfo"]), !backInfo.isEmpty else {
            fail(error, channel: "wxpay", message: "backInfo 为空")
            return
        }

        let request = LampsWeChatPay.Request(
            appId: LampsJSONValue.stringValue(backInfo["appid"], trim: true),
            partnerId: LampsJSONValue.stringValue(backInfo["partnerid"], trim: true),
            prepayId: LampsJSONValue.stringValue(backInfo["prepayid"], trim: true),
            packageValue: LampsJSONValue.stringValue(backInfo["package"], trim: true),
            nonceStr: LampsJSONValue.stringValue(backInfo["noncestr"], trim: true),
            timeStamp: UInt32(clamping: LampsJSONValue.intValue(backInfo["timestamp"])),
            sign: LampsJSONValue.stringValue(backInfo["sign"], trim: true)
        )
        guard !request.appId.isEmpty,
              !request.partnerId.isEmpty,
              !request.prepayId.isEmpty,
              !request.packageValue.isEmpty,
              !request.nonceStr.isEmpty,
              request.timeStamp > 0,
              !request.sign.isEmpty else {
            fail(error, channel: "wxpay", message: "backInfo 不完整")
            return
        }

        let universalLink = Lamps.wechatUniversalLink
        guard !universalLink.isEmpty else {
            fail(error, channel: "wxpay", message: "未配置微信 Universal Link")
            return
        }

        guard LampsWeChatPay.isAvailable else {
            fail(error, channel: "wxpay", message: "宿主未集成微信 SDK")
            return
        }

        let started = LampsWeChatPay.pay(request: request, universalLink: universalLink) { [weak self] outcome in
            self?.completeWeixin(outcome, success: success, error: error)
        }
        if !started {
            fail(error, channel: "wxpay", message: "宿主未集成微信 SDK")
        }
    }

    func completeAlipay(
        _ outcome: LampsAlipayPay.Outcome,
        success: LampsPayBridgeCallback?,
        error: LampsPayBridgeCallback?
    ) {
        guard !outcome.resultStatus.isEmpty else {
            fail(
                error,
                channel: "alipay",
                message: outcome.message.isEmpty ? "fail" : outcome.message
            )
            return
        }
        let status: String
        switch outcome.resultStatus {
        case "9000":
            status = "success"
        case "6001":
            status = "cancel"
        default:
            status = "fail"
        }
        let body = callbackBody(
            channel: "alipay",
            status: status,
            code: outcome.resultStatus,
            msg: outcome.memo
        )
        if outcome.resultStatus == "9000" {
            success?(body)
        } else {
            error?(body)
        }
    }

    func completeWeixin(
        _ outcome: LampsWeChatPay.Outcome,
        success: LampsPayBridgeCallback?,
        error: LampsPayBridgeCallback?
    ) {
        guard outcome.message.isEmpty else {
            fail(error, channel: "wxpay", message: outcome.message)
            return
        }
        let status: String
        switch outcome.errCode {
        case 0:
            status = "success"
        case -2:
            status = "cancel"
        default:
            status = "fail"
        }
        let body = callbackBody(
            channel: "wxpay",
            status: status,
            code: String(outcome.errCode),
            msg: outcome.errStr
        )
        if outcome.errCode == 0 {
            success?(body)
        } else {
            error?(body)
        }
    }

    func dictionary(_ value: Any?) -> [AnyHashable: Any]? {
        if let dict = value as? [AnyHashable: Any] {
            return dict
        }
        if let dict = value as? [String: Any] {
            return dict
        }
        if let dict = value as? NSDictionary {
            var result: [AnyHashable: Any] = [:]
            dict.forEach { key, item in
                if let key = key as? AnyHashable {
                    result[key] = item
                }
            }
            return result
        }
        return nil
    }

    func callbackBody(
        channel: String,
        status: String,
        code: String,
        msg: String
    ) -> [AnyHashable: Any] {
        [
            "channel": channel,
            "status": status,
            "detail": [
                "code": code,
                "msg": msg
            ]
        ]
    }

    func fail(_ error: LampsPayBridgeCallback?, channel: String, message: String) {
        LampsSDKLog.debug("bridge thirdPartyPay.order fail: \(message)")
        error?(callbackBody(channel: channel, status: "fail", code: "", msg: message))
    }
}
