import UIKit
import LampsSDK

@main
@objc(LAMPSSDKAppDelegate)
final class LAMPSSDKAppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        Lamps.behaviorHandler = { behavior in
            NSLog(
                "[LampsSDK Demo] behavior %@ %@ %@",
                behavior.event.name,
                behavior.pageType.name,
                String(describing: behavior.data)
            )
        }

        let config = LampsSDKConfig()
        config.appId = "10002"
        config.alipayURLScheme = "lampsalipay"
        config.wechatUniversalLink = "https://static.hoorahgo.com/share/"
        config.debugLogEnabled = true
        config.userPortraits = ["sports", "game"]
        Lamps.start(config: config) { success, error in
            if !success {
                NSLog("[LampsSDK Demo] start failed: %@", error?.localizedDescription ?? "")
                return
            }
            NSLog("[LampsSDK Demo] start success")
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(
            name: "Default Configuration",
            sessionRole: connectingSceneSession.role
        )
        configuration.delegateClass = LAMPSSDKSceneDelegate.self
        return configuration
    }

    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        Lamps.handleOpenURL(url)
    }

    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        Lamps.handleOpenUniversalLink(userActivity)
    }
}

final class LAMPSSDKSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = LAMPSSDKNavigationController(
            rootViewController: LAMPSSDKViewController()
        )
        window.makeKeyAndVisible()
        self.window = window
        handle(connectionOptions.urlContexts)
        handle(connectionOptions.userActivities)
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        handle(URLContexts)
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        _ = Lamps.handleOpenUniversalLink(userActivity)
    }

    private func handle(_ contexts: Set<UIOpenURLContext>) {
        for context in contexts {
            _ = Lamps.handleOpenURL(context.url)
        }
    }

    private func handle(_ activities: Set<NSUserActivity>) {
        for activity in activities {
            _ = Lamps.handleOpenUniversalLink(activity)
        }
    }
}

/// Demo 导航容器：隐藏导航栏或自定义返回按钮时，仍启用系统侧滑返回。
private final class LAMPSSDKNavigationController: UINavigationController, UIGestureRecognizerDelegate {
    override func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.isEnabled = true
        interactivePopGestureRecognizer?.delegate = self
    }

    override var childForStatusBarStyle: UIViewController? {
        topViewController
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        gestureRecognizer == interactivePopGestureRecognizer
    }
}
