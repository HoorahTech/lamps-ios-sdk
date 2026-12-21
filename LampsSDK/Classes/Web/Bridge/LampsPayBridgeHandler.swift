import Foundation

/// 第三方支付。对齐虎扑 `hupu.thirdPartyPay.order` 的 `alipay` / `weixin` 渠道。
/// 真正调支付宝在 `AlipayAdapter`，调微信在 `WeChatAdapter`。Core 未注册对应 Adapter 时直接失败。
@objcMembers
final class LampsPayBridgeHandler: NSObject, LampsBridgeHandler {
    weak var bridge: LampsBridge?

    /// H5 支付方法名。`bridgeReady.supportedBridges` 在支付宝或微信可用时带回。
    static let orderMethod = "lamps.thirdPartyPay.order"

    var supportedMethods: [String] {
        [Self.orderMethod]
    }

    func handle(
        method: String,
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard method == Self.orderMethod else {
            error?(["msg": "unsupported method: \(method)"])
            return
        }

        let channel = LampsJSONValue.stringValue(data["channel"], trim: true)
        guard !channel.isEmpty else {
            fail(error, message: "缺少 channel")
            return
        }

        switch channel.lowercased() {
        case "alipay":
            handleAlipay(data: data, success: success, error: error)
        case "weixin":
            handleWeixin(data: data, success: success, error: error)
        default:
            fail(error, message: "暂不支持该支付渠道: \(channel)")
        }
    }
}

private extension LampsPayBridgeHandler {
    func handleAlipay(
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        let order = LampsJSONValue.stringValue(data["orderInfo"], trim: true)
        guard !order.isEmpty else {
            fail(error, message: "orderInfo 为空")
            return
        }

        let scheme = Lamps.alipayURLScheme
        guard !scheme.isEmpty else {
            fail(error, message: "未配置支付宝回跳 Scheme")
            return
        }

        guard LampsAlipayPay.isAvailable else {
            fail(error, message: "宿主未集成支付宝 SDK")
            return
        }

        let started = LampsAlipayPay.pay(order: order, scheme: scheme) { [weak self] outcome in
            self?.completeAlipay(outcome, success: success, error: error)
        }
        if !started {
            fail(error, message: "宿主未集成支付宝 SDK")
        }
    }

    func handleWeixin(
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard let backInfo = dictionary(data["backInfo"]), !backInfo.isEmpty else {
            fail(error, message: "backInfo 为空")
            return
        }

        let request = LampsWeChatPay.Request(
            appId: LampsJSONValue.stringValue(backInfo["appid"], trim: true),
            partnerId: LampsJSONValue.stringValue(backInfo["partnerid"], trim: true),
            prepayId: LampsJSONValue.stringValue(backInfo["prepayid"], trim: true),
            package: LampsJSONValue.stringValue(backInfo["package"], trim: true),
            nonceStr: LampsJSONValue.stringValue(backInfo["noncestr"], trim: true),
            timeStamp: UInt32(clamping: LampsJSONValue.intValue(backInfo["timestamp"])),
            sign: LampsJSONValue.stringValue(backInfo["sign"], trim: true)
        )
        guard !request.appId.isEmpty,
              !request.partnerId.isEmpty,
              !request.prepayId.isEmpty,
              !request.package.isEmpty,
              !request.nonceStr.isEmpty,
              request.timeStamp > 0,
              !request.sign.isEmpty else {
            fail(error, message: "backInfo 不完整")
            return
        }

        let universalLink = Lamps.wechatUniversalLink
        guard !universalLink.isEmpty else {
            fail(error, message: "未配置微信 Universal Link")
            return
        }

        guard LampsWeChatPay.isAvailable else {
            fail(error, message: "宿主未集成微信 SDK")
            return
        }

        let started = LampsWeChatPay.pay(request: request, universalLink: universalLink) { [weak self] outcome in
            self?.completeWeixin(outcome, success: success, error: error)
        }
        if !started {
            fail(error, message: "宿主未集成微信 SDK")
        }
    }

    func completeAlipay(
        _ outcome: LampsAlipayPay.Outcome,
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard !outcome.resultStatus.isEmpty else {
            fail(error, message: outcome.message.isEmpty ? "fail" : outcome.message)
            return
        }
        let msg: String
        switch outcome.resultStatus {
        case "9000":
            msg = "success"
        case "6001":
            msg = "cancel"
        default:
            msg = "fail"
        }
        let body: [AnyHashable: Any] = [
            "msg": msg,
            "channel": "alipay",
            "resultStatus": outcome.resultStatus,
            "result": outcome.result,
            "memo": outcome.memo
        ]
        if outcome.resultStatus == "9000" {
            success?(body)
        } else {
            error?(body)
        }
    }

    func completeWeixin(
        _ outcome: LampsWeChatPay.Outcome,
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard outcome.message.isEmpty else {
            fail(error, message: outcome.message)
            return
        }
        let msg: String
        switch outcome.errCode {
        case 0:
            msg = "success"
        case -2:
            msg = "cancel"
        default:
            msg = "fail"
        }
        let body: [AnyHashable: Any] = [
            "msg": msg,
            "channel": "weixin",
            "errCode": outcome.errCode,
            "errStr": outcome.errStr
        ]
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

    func fail(_ error: LampsBridgeToH5Callback?, message: String) {
        LampsSDKLog.debug("bridge thirdPartyPay.order fail: \(message)")
        error?(["msg": message])
    }
}
