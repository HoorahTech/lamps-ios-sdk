import Foundation

/// H5 调用 `lamps.common.bridgeReady`（兼容 `bridgeReady`）获取客户端参数。
@objcMembers
final class LampsReadyBridgeHandler: NSObject, LampsBridgeHandler {
    weak var bridge: LampsBridge?

    var supportedMethods: [String] {
        [Method.bridgeReady]
    }

    func handle(
        method: String,
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard method == Method.bridgeReady else {
            error?(["msg": "unsupported method: \(method)"])
            return
        }
        var info = LampsBridgeClientInfo.dictionary(
            displayMode: bridge?.webView?.displayMode ?? "",
            dayNightMode: bridge?.webView?.dayNightMode,
            hideTitle: bridge?.webView?.hideTitle ?? false
        )
        var bridges: [String] = []
        var payChannels: [String] = []
        if LampsAlipayPay.isAvailable {
            payChannels.append("alipay")
        }
        if LampsWeChatPay.isAvailable {
            payChannels.append("wxpay")
        }
        if !payChannels.isEmpty {
            bridges.append(LampsPayBridgeHandler.orderMethod)
        }
        info["supportedBridges"] = bridges
        info["payChannels"] = payChannels
        LampsSDKLog.debug(
            "bridgeReady os=\(info["os"] ?? "")/\(info["osVer"] ?? "") brand=\(info["phoneBrand"] ?? "") network=\(info["network"] ?? "") size=\(info["clientWidth"] ?? "")x\(info["clientHeight"] ?? "") density=\(info["density"] ?? "") statusBar=\(info["statusBarHeight"] ?? "") sdk=\(info["sdkVersion"] ?? "") appVer=\(info["appVer"] ?? "") displayMode=\(info["displayMode"] ?? "") night=\(info["night"] ?? "") hideTitle=\(info["hideTitle"] ?? "") env=\(info["env"] ?? "") cidLen=\((info["cid"] as? String)?.count ?? 0) uidLen=\((info["uid"] as? String)?.count ?? 0) supportedBridges=\(bridges) payChannels=\(payChannels)"
        )
        guard JSONSerialization.isValidJSONObject(info) else {
            error?(["msg": "device info 序列化失败"])
            return
        }
        success?(info)
    }
}

private extension LampsReadyBridgeHandler {
    enum Method {
        static let bridgeReady = "lamps.common.bridgeReady"
    }
}
