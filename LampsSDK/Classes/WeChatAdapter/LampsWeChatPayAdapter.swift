#if LampsADAPTER_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
@_spi(LampsAdapter) import LampsPay
#endif

import Foundation
// 编进 LampsSDK 模块。普通 import 会写进 swiftinterface，下游 import LampsSDK 时必须能找到微信 SDK。
// 虎扑 SNS 里的 libWeChatSDK.a 没有 module map，这份搜索路径只挂在 LampsSDK target 上，所以必须藏进实现。
@_implementationOnly import WeChatSDK

/// 直接调用宿主已链接的微信 SDK。本文件只在 `WeChatAdapter` 中编译。
final class LampsWeChatSDKPay: NSObject, LampsWeChatPaying, WXApiDelegate {
    static let shared = LampsWeChatSDKPay()

    private var completion: ((LampsWeChatPayOutcome) -> Void)?

    func pay(
        request: LampsWeChatPayRequest,
        universalLink: String,
        completion: @escaping (LampsWeChatPayOutcome) -> Void
    ) -> Bool {
        guard WXApi.isWXAppInstalled() else {
            LampsSDKLog.debug("wechat pay unavailable: app not installed")
            DispatchQueue.main.async {
                completion(LampsWeChatPayOutcome(errCode: 0, errStr: "", message: "未安装微信"))
            }
            return true
        }

        self.completion = completion
        let registered = WXApi.registerApp(request.appId, universalLink: universalLink)
        LampsSDKLog.debug(
            "wechat pay register=\(registered) appIdLen=\(request.appId.count) linkLen=\(universalLink.count)"
        )
        guard registered else {
            DispatchQueue.main.async { [weak self] in
                self?.finish(LampsWeChatPayOutcome(errCode: 0, errStr: "", message: "微信注册失败"))
            }
            return true
        }

        let payReq = PayReq()
        payReq.partnerId = request.partnerId
        payReq.prepayId = request.prepayId
        payReq.package = request.packageValue
        payReq.nonceStr = request.nonceStr
        payReq.timeStamp = request.timeStamp
        payReq.sign = request.sign
        WXApi.send(payReq) { [weak self] success in
            LampsSDKLog.debug("wechat sendReq success=\(success)")
            guard !success else { return }
            DispatchQueue.main.async {
                self?.finish(LampsWeChatPayOutcome(errCode: 0, errStr: "", message: "无法发起微信支付"))
            }
        }
        return true
    }

    func handleOpenURL(_ url: URL) -> Bool {
        guard completion != nil else { return false }
        let handled = WXApi.handleOpen(url, delegate: self)
        if handled {
            LampsSDKLog.debug("wechat openURL")
        }
        return handled
    }

    func handleOpenUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        guard completion != nil else { return false }
        let handled = WXApi.handleOpenUniversalLink(userActivity, delegate: self)
        if handled {
            LampsSDKLog.debug("wechat universalLink")
        }
        return handled
    }

    func onReq(_ req: BaseReq) {}

    func onResp(_ resp: BaseResp) {
        guard resp is PayResp else { return }
        let outcome = LampsWeChatPayOutcome(
            errCode: Int(resp.errCode),
            errStr: resp.errStr,
            message: ""
        )
        DispatchQueue.main.async { [weak self] in
            self?.finish(outcome)
        }
    }

    func onNeedGrantReadPasteBoardPermission(
        with openURL: URL,
        completion: @escaping WXGrantReadPasteBoardPermissionCompletion
    ) {
        // iOS 16+ 不授权读剪切板会收不到 onResp。
        _ = completion()
    }

    private func finish(_ outcome: LampsWeChatPayOutcome) {
        guard let current = completion else { return }
        completion = nil
        LampsSDKLog.debug(
            "wechat result errCode=\(outcome.errCode) errStrLen=\(outcome.errStr.count) message=\(outcome.message)"
        )
        current(outcome)
    }
}

@objc(LampsWeChatPayRegistrar)
final class LampsWeChatPayRegistrar: NSObject, LampsPluginRegistering {
    private static let lock = NSLock()
    private static var didRegister = false

    @objc static func registerIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !didRegister else { return }
        didRegister = true
        LampsWeChatPay.register(LampsWeChatSDKPay.shared)
    }
}
