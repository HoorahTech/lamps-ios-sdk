import Foundation
import UIKit
import WebKit

/// UI 相关 Bridge：关闭 H5 页、状态栏等。
@objcMembers
final class LampsUIBridgeHandler: NSObject, LampsBridgeHandler {
    weak var bridge: LampsBridge?

    var supportedMethods: [String] {
        [Method.pageClose, Method.statusBar, Method.webViewWidthLimit, Method.reload]
    }

    func handle(
        method: String,
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        switch method {
        case Method.pageClose:
            closePage(success: success, error: error)
        case Method.webViewWidthLimit:
            applyWebViewWidthLimit(data: data, success: success, error: error)
        case Method.reload:
            reloadPage(success: success, error: error)
        case Method.statusBar:
            applyStatusBar(data: data, success: success, error: error)
        default:
            error?(["msg": "unsupported method: \(method)"])
        }
    }
}

private extension LampsUIBridgeHandler {
    enum Method {
        static let webViewWidthLimit = "lamps.ui.setWebViewWidthLimit"
        static let pageClose = "lamps.ui.pageclose"
        static let statusBar = "lamps.common.statusBar"
        static let reload = "lamps.common.reload"
    }

    enum StatusBarKey {
        static let showStatusBar = "showStatusBar"
        static let immersive = "statusBarImmersive"
        static let backgroundColor = "backgroundColor"
        static let fontStyle = "statusBarFontStyle"
    }

    func applyWebViewWidthLimit(
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard let enabled = LampsJSONValue.strictBool(data["enabled"]) else {
            error?(["success": false, "msg": "enabled 必须为 boolean"])
            return
        }
        let apply = { [weak self] in
            guard let layout = self?.bridge?.webView?.widthLayout else {
                error?(["success": false, "msg": "找不到 WebView 布局容器"])
                return
            }
            layout.setEnabled(enabled)
            success?(["msg": "success"])
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }

    func applyStatusBar(
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard let page = hostViewController() as? LampsWebViewController else {
            LampsSDKLog.debug("bridge common.statusBar skip: no LampsWebViewController")
            error?(["msg": "找不到 LampsWebViewController 容器"])
            return
        }

        let showStatusBar = LampsJSONValue.boolValue(data[StatusBarKey.showStatusBar], default: true)
        let immersive = LampsJSONValue.boolValue(data[StatusBarKey.immersive], default: true)
        let fontStyle = LampsJSONValue.intValue(data[StatusBarKey.fontStyle], default: 1)
        let colorText = LampsJSONValue.stringValue(data[StatusBarKey.backgroundColor], trim: true)
        let backgroundColor: UIColor?
        if colorText.isEmpty {
            backgroundColor = nil
        } else if let color = LampsColor.color(fromHex: colorText) {
            backgroundColor = color
        } else {
            LampsSDKLog.debug("bridge common.statusBar ignore invalid backgroundColor=\(colorText)")
            backgroundColor = nil
        }

        LampsSDKLog.debug(
            "bridge common.statusBar show=\(showStatusBar) immersive=\(immersive) fontStyle=\(fontStyle) bg=\(colorText)"
        )
        page.applyStatusBar(
            showStatusBar: showStatusBar,
            immersive: immersive,
            backgroundColor: backgroundColor,
            fontStyle: fontStyle
        )
        success?(["msg": "success"])
    }

    func reloadPage(success: LampsBridgeToH5Callback?, error: LampsBridgeToH5Callback?) {
        let apply = { [weak self] in
            guard let webView = self?.bridge?.webView else {
                LampsSDKLog.debug("bridge common.reload skip: no webView")
                error?(["msg": "找不到 WebView"])
                return
            }
            // reload() 刷新当前文档，不改 URL，也不往前进后退历史里压一条新记录。
            webView.reload()
            LampsSDKLog.debug("bridge common.reload")
            success?(["msg": "success"])
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }

    func closePage(success: LampsBridgeToH5Callback?, error: LampsBridgeToH5Callback?) {
        if let closeHandler = bridge?.webView?.closeHandler {
            LampsSDKLog.debug("bridge ui.pageclose via closeHandler")
            success?(["msg": "success"])
            closeHandler()
            return
        }

        guard let host = hostViewController() else {
            LampsSDKLog.debug("bridge ui.pageclose skip: no host vc")
            error?(["msg": "无法关闭页面"])
            return
        }

        LampsSDKLog.debug("bridge ui.pageclose via host vc")
        success?(["msg": "success"])
        closeHost(host)
    }

    func closeHost(_ host: UIViewController) {
        if let page = host as? LampsWebViewController {
            page.closePage()
            return
        }
        if let navigationController = host.navigationController,
           navigationController.presentingViewController != nil {
            navigationController.dismiss(animated: true)
            return
        }
        if host.presentingViewController != nil {
            host.dismiss(animated: true)
            return
        }
        host.navigationController?.popViewController(animated: true)
    }

    func hostViewController() -> UIViewController? {
        var responder: UIResponder? = bridge?.webView
        while let current = responder {
            if let vc = current as? UIViewController {
                return vc
            }
            responder = current.next
        }
        return nil
    }
}
