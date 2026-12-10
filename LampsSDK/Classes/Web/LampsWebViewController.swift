import UIKit
import WebKit

/// 全屏活动容器：隐藏系统导航栏，整页交给 H5。
///
/// 请 `push` 或 `present` 本页。关闭由 H5 Bridge `close` 触发，也可调用 `closePage()`。
/// 主文档加载失败时，页内会盖原生失败页，可重试或关闭，避免白屏后无法返回。
/// 游戏 H5 请使用 `LampsGameWebViewController`。
@objcMembers
public class LampsWebViewController: UIViewController {
    /// 当前活动 URL；本地 HTML 模式下为空字符串。
    public let urlString: String
    /// 本地 HTML；通过 URL 打开时为 `nil`。
    public let htmlString: String?
    /// 透传给 H5 的展示形态，见 `LampsBridgeClientInfo.DisplayMode`。未设置时为空。
    var displayMode: String = ""
    /// 日夜间。未设置时由 Bridge 回落到 `LampsSDKConfig.dayNightMode`。
    @nonobjc
    var dayNightMode: LampsDayNightMode?
    /// 是否隐藏 H5 标题栏。来自本次 `LampsGameCenterConfig`，未设置时不隐藏。
    var hideTitle = false
    /// 游戏中心页或游戏页的行为访问。宿主直接创建的普通活动页为空。
    var behaviorVisit: LampsBehaviorVisit?

    private var previousNavigationBarHidden: Bool?
    private var webViewTopConstraint: NSLayoutConstraint?
    /// 显示系统状态栏。默认 `true`。
    private var showsStatusBar = true
    /// 沉浸式：`true` WebView 从屏幕顶部布局；`false` 从状态栏下方开始。默认 `true`。
    private var statusBarImmersive = true
    /// `0` 浅色状态栏文字，`1` 深色。默认 `1`。
    private var statusBarFontStyle = 1
    private var statusBarBackgroundColor: UIColor = .white
    /// 直接改系统状态栏前记下的原样式，离开页面后还原。
    private var previousApplicationStatusBarStyle: UIStatusBarStyle?
    private var previousApplicationStatusBarHidden: Bool?

    /// 页面内 WebView，仅 SDK 内部使用。
    private lazy var webView: LampsWebView = {
        let webView = LampsWebView(displayMode: displayMode, dayNightMode: dayNightMode, hideTitle: hideTitle)
        webView.closeHandler = { [weak self] in
            self?.closePage()
        }
        webView.reloadHandler = { [weak self] in
            self?.reloadPage()
        }
        return webView
    }()

    /// 打开远端活动页。
    @objc(initWithURLString:)
    public convenience init(urlString: String) {
        self.init(urlString: urlString, htmlString: nil)
    }

    /// 加载本地 HTML，建议仅用于调试。
    @objc(initWithHTMLString:)
    public convenience init(htmlString: String) {
        self.init(urlString: "", htmlString: htmlString)
    }

    public init(urlString: String, htmlString: String?) {
        self.urlString = urlString
        self.htmlString = htmlString
        super.init(nibName: nil, bundle: nil)
        modalPresentationCapturesStatusBarAppearance = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        behaviorVisit?.close()
    }

    /// 开始统计这一次打开。重复调用保留第一次。须在 WebView 开始加载前调用。
    func beginBehaviorVisit(
        kind: LampsBehaviorVisit.Kind,
        gameId: String? = nil,
        parent: LampsBehaviorVisit? = nil,
        trackParams: [String: String] = [:]
    ) {
        guard behaviorVisit == nil else { return }
        let visit = LampsBehaviorVisit(
            kind: kind,
            gameId: gameId,
            parent: parent,
            trackParams: trackParams
        )
        behaviorVisit = visit
        LampsBehaviorTracker.shared.track(visit)
    }

    public override var prefersStatusBarHidden: Bool {
        !showsStatusBar
    }

    public override var preferredStatusBarStyle: UIStatusBarStyle {
        if statusBarFontStyle == 0 {
            return .lightContent
        }
        if #available(iOS 13.0, *) {
            return .darkContent
        }
        return .default
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = statusBarBackgroundColor
        view.addSubview(webView)
        webView.installWidthLayout(in: view)
        let top = makeWebViewTopConstraint()
        webViewTopConstraint = top
        NSLayoutConstraint.activate([
            top,
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        if let htmlString = htmlString {
            webView.loadHTMLString(htmlString, baseURL: nil)
        } else {
            webView.load(urlString: urlString)
        }
        behaviorVisit?.pageDidOpen()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        webView.widthLayout?.updateLayout()
    }

    public override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        view.setNeedsLayout()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        webView.notifyContainerWillAppear()
        if let navigationController {
            if previousNavigationBarHidden == nil {
                previousNavigationBarHidden = navigationController.isNavigationBarHidden
            }
            navigationController.setNavigationBarHidden(true, animated: animated)
        }
        if previousApplicationStatusBarStyle != nil {
            updateStatusBarAppearance()
        }
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // 取消的侧滑不会进这里。激励视频盖住、或中心上再打开游戏，这两个标记都是 false。
        if isMovingFromParent || isBeingDismissed || navigationController?.isBeingDismissed == true {
            behaviorVisit?.close()
        }
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        webView.notifyContainerWillDisappear()
        let leaving = isMovingFromParent || isBeingDismissed
        if leaving {
            restoreApplicationStatusBarIfNeeded()
        }
        guard leaving,
              let navigationController,
              let previousNavigationBarHidden else { return }
        // 仅在自身被移出导航栈时恢复，避免 push 下级页时误恢复
        navigationController.setNavigationBarHidden(previousNavigationBarHidden, animated: animated)
    }

    /// 由 `lamps.common.statusBar` 调用。`backgroundColor` 为 `nil` 时不改容器背景。
    func applyStatusBar(
        showStatusBar: Bool,
        immersive: Bool,
        backgroundColor: UIColor?,
        fontStyle: Int
    ) {
        var statusBarNeedsUpdate = false
        if showsStatusBar != showStatusBar {
            showsStatusBar = showStatusBar
            statusBarNeedsUpdate = true
        }
        let style = fontStyle == 0 ? 0 : 1
        if statusBarFontStyle != style {
            statusBarFontStyle = style
            statusBarNeedsUpdate = true
        }
        if let backgroundColor {
            statusBarBackgroundColor = backgroundColor
            if isViewLoaded {
                view.backgroundColor = backgroundColor
            }
        }
        if statusBarImmersive != immersive {
            statusBarImmersive = immersive
            if isViewLoaded {
                updateWebViewTopInset()
            }
        }
        if statusBarNeedsUpdate {
            updateStatusBarAppearance()
        }
    }

    /// 关闭当前页：栈内有上级则 `pop`，自身或所在导航容器为模态根页时才 `dismiss`。
    @objc
    public func closePage() {
        if let navigationController, navigationController.viewControllers.count > 1 {
            navigationController.popViewController(animated: true)
            return
        }
        if let navigationController, navigationController.presentingViewController != nil {
            navigationController.dismiss(animated: true)
            return
        }
        if presentingViewController != nil {
            dismiss(animated: true)
            return
        }
        navigationController?.popViewController(animated: true)
    }

    /// 调试用。在主帧文档开始时执行这段脚本，`reload()` 之后仍会执行。须在页面开始加载前调用。正式接入不要用。
    public func addDebugScript(_ source: String) {
        let script = WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        webView.configuration.userContentController.addUserScript(script)
    }

    /// 重新加载当前页：本地 HTML 再注入一次，否则按原 URL 重新请求。
    @objc
    public func reloadPage() {
        if let htmlString = htmlString {
            webView.loadHTMLString(htmlString, baseURL: nil)
            return
        }
        webView.load(urlString: urlString)
    }

    private func makeWebViewTopConstraint() -> NSLayoutConstraint {
        if statusBarImmersive {
            return webView.topAnchor.constraint(equalTo: view.topAnchor)
        }
        return webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor)
    }

    private func updateWebViewTopInset() {
        webViewTopConstraint?.isActive = false
        let top = makeWebViewTopConstraint()
        top.isActive = true
        webViewTopConstraint = top
        view.setNeedsLayout()
    }

    /// 虎扑把 `UIViewControllerBasedStatusBarAppearance` 设为 false 后，系统不读 `preferredStatusBarStyle`，只能改 `UIApplication`。
    private func updateStatusBarAppearance() {
        let viewControllerBased = (Bundle.main.object(
            forInfoDictionaryKey: "UIViewControllerBasedStatusBarAppearance"
        ) as? NSNumber)?.boolValue ?? true
        if viewControllerBased {
            setNeedsStatusBarAppearanceUpdate()
            return
        }
        let application = UIApplication.shared
        if previousApplicationStatusBarStyle == nil {
            previousApplicationStatusBarStyle = application.statusBarStyle
            previousApplicationStatusBarHidden = application.isStatusBarHidden
        }
        application.setStatusBarHidden(!showsStatusBar, with: .none)
        application.setStatusBarStyle(preferredStatusBarStyle, animated: false)
    }

    private func restoreApplicationStatusBarIfNeeded() {
        guard let style = previousApplicationStatusBarStyle,
              let hidden = previousApplicationStatusBarHidden else { return }
        let application = UIApplication.shared
        application.setStatusBarHidden(hidden, with: .none)
        application.setStatusBarStyle(style, animated: false)
        previousApplicationStatusBarStyle = nil
        previousApplicationStatusBarHidden = nil
    }
}
