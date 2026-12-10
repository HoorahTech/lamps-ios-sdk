import Foundation
import UIKit

/// 游戏页 Bridge：`lamps.game.open` 打开 `LampsGameWebViewController`，`lamps.game.actionBar` 显示或隐藏悬浮操作栏。
/// 内嵌游戏中心（`displayMode=embed`）走 present；独立游戏中心页走 `pushOrPresent`。
@objcMembers
final class LampsGamePageBridgeHandler: NSObject, LampsBridgeHandler {
    weak var bridge: LampsBridge?

    var supportedMethods: [String] {
        [Method.open, Method.actionBar]
    }

    func handle(
        method: String,
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        switch method {
        case Method.open:
            openGame(data: data, success: success, error: error)
        case Method.actionBar:
            applyActionBar(data: data, success: success, error: error)
        default:
            error?(["msg": "unsupported method: \(method)"])
        }
    }
}

private extension LampsGamePageBridgeHandler {
    func openGame(
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        let urlString = LampsJSONValue.stringValue(data["url"], trim: true)
        guard let url = LampsWebView.makeURL(from: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            LampsSDKLog.debug("bridge game.open skip: invalid url=\(urlString)")
            reportOpenFailure(
                gameId: LampsGameLink.gameId(from: urlString),
                error: LampsSDKError.gamePageUnavailable("url 无效，须为完整 http(s) URL").nsError,
                trackParams: centerTrackParams()
            )
            error?(["msg": "url 无效，须为完整 http(s) URL"])
            return
        }

        guard let host = hostViewController() else {
            LampsSDKLog.debug("bridge game.open skip: no host vc")
            reportOpenFailure(
                gameId: LampsGameLink.gameId(from: urlString),
                error: LampsSDKError.noHostViewController("无法找到打开游戏页的容器").nsError,
                trackParams: centerTrackParams()
            )
            error?(["msg": "无法找到打开游戏页的容器"])
            return
        }

        LampsSDKLog.debug("bridge game.open url=\(urlString) embed=\(isEmbedDisplayMode)")
        let page = LampsGameWebViewController(urlString: urlString)
        let parent = LampsBehaviorContext.centerVisit(from: bridge?.webView)
        page.beginBehaviorVisit(
            kind: .game,
            gameId: LampsGameLink.gameId(from: urlString),
            parent: parent,
            trackParams: parent?.trackParams ?? centerTrackParams()
        )
        // 内嵌游戏中心不能 push 进宿主栈：侧滑、导航栏都由宿主导航容器接管，接入方无法配置。
        if isEmbedDisplayMode {
            LampsNavigator.presentInNavigationController(page, from: host)
        } else {
            LampsNavigator.pushOrPresent(page, from: host)
        }
        success?(["msg": "success"])
    }

    func applyActionBar(
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        guard let visible = LampsJSONValue.strictBool(data["visible"]) else {
            error?(["msg": "visible 必须为 boolean"])
            return
        }
        let apply = { [weak self] in
            guard let page = self?.hostViewController() as? LampsGameWebViewController else {
                LampsSDKLog.debug("bridge game.actionBar skip: not game page")
                error?(["msg": "只对游戏页生效"])
                return
            }
            page.setActionBarVisible(visible)
            LampsSDKLog.debug("bridge game.actionBar visible=\(visible)")
            success?(["msg": "success"])
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }
}

private extension LampsGamePageBridgeHandler {
    enum Method {
        static let open = "lamps.game.open"
        static let actionBar = "lamps.game.actionBar"
    }

    /// `makeGameCenterView` 会把 WebView 标成 `embed`。
    var isEmbedDisplayMode: Bool {
        bridge?.webView?.displayMode == LampsBridgeClientInfo.DisplayMode.embed
    }

    func reportOpenFailure(gameId: String?, error: NSError, trackParams: [String: String]) {
        LampsBehaviorTracker.shared.reportOpenFailure(
            kind: .game,
            gameId: gameId,
            error: error,
            trackParams: trackParams
        )
    }

    func centerTrackParams() -> [String: String] {
        LampsBehaviorContext.centerTrackParams(from: bridge?.webView)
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
