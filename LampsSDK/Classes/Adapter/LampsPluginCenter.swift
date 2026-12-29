import Foundation
import ObjectiveC

/// 扩展模块挂到 WebView Bridge 上的 Handler。Core 不感知具体业务。
@_spi(LampsAdapter)
public protocol LampsPluginBridgeHandling: AnyObject {
    var supportedPluginMethods: [String] { get }

    func handlePlugin(
        method: String,
        data: [AnyHashable: Any],
        success: (([AnyHashable: Any]) -> Void)?,
        error: (([AnyHashable: Any]) -> Void)?
    )
}

/// 扩展模块的补注册入口。`+load` 之外，Core 会在启动、WebView 和回跳时再调一次。
@_spi(LampsAdapter)
@objc public protocol LampsPluginRegistering: NSObjectProtocol {
    static func registerIfNeeded()
}

/// Adapter / Pay 向 Core 注册 Bridge、回跳和 `bridgeReady` 附加字段。
/// 未注册时，对应入口保持空实现。
@_spi(LampsAdapter)
public enum LampsPluginCenter {
    private static let lock = NSLock()
    private static var handlerFactories: [() -> LampsPluginBridgeHandling] = []
    private static var openURLHandlers: [(URL) -> Bool] = []
    private static var universalLinkHandlers: [(NSUserActivity) -> Bool] = []
    private static var readyInfoProviders: [() -> [String: Any]] = []
    private static let registerSelector = NSSelectorFromString("registerIfNeeded")

    public static func registerBridgeHandlerFactory(_ factory: @escaping () -> LampsPluginBridgeHandling) {
        lock.lock()
        handlerFactories.append(factory)
        lock.unlock()
    }

    public static func registerOpenURLHandler(_ handler: @escaping (URL) -> Bool) {
        lock.lock()
        openURLHandlers.append(handler)
        lock.unlock()
    }

    public static func registerOpenUniversalLinkHandler(_ handler: @escaping (NSUserActivity) -> Bool) {
        lock.lock()
        universalLinkHandlers.append(handler)
        lock.unlock()
    }

    public static func registerReadyInfoProvider(_ provider: @escaping () -> [String: Any]) {
        lock.lock()
        readyInfoProviders.append(provider)
        lock.unlock()
    }

    /// 发现已链接的扩展注册器并调用 `registerIfNeeded`。可重复调用。
    static func ensurePluginsLoaded() {
        for cls in discoverPluginRegistrars() {
            invokeRegisterIfNeeded(on: cls)
        }
    }

    static func makeBridgeHandlers() -> [LampsPluginBridgeHandling] {
        ensurePluginsLoaded()
        lock.lock()
        let factories = handlerFactories
        lock.unlock()
        return factories.map { $0() }
    }

    static func handleOpenURL(_ url: URL) -> Bool {
        ensurePluginsLoaded()
        lock.lock()
        let handlers = openURLHandlers
        lock.unlock()
        for handler in handlers where handler(url) {
            return true
        }
        return false
    }

    static func handleOpenUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        ensurePluginsLoaded()
        lock.lock()
        let handlers = universalLinkHandlers
        lock.unlock()
        for handler in handlers where handler(userActivity) {
            return true
        }
        return false
    }

    static func readyInfo() -> [String: Any] {
        ensurePluginsLoaded()
        lock.lock()
        let providers = readyInfoProviders
        lock.unlock()
        var info: [String: Any] = [:]
        for provider in providers {
            for (key, value) in provider() {
                info[key] = value
            }
        }
        return info
    }

    private static func discoverPluginRegistrars() -> [AnyClass] {
        guard let proto = NSProtocolFromString("LampsPluginRegistering") else { return [] }
        var count: UInt32 = 0
        guard let classList = objc_copyClassList(&count) else { return [] }
        defer { free(UnsafeMutableRawPointer(mutating: classList)) }

        var registrars: [AnyClass] = []
        for index in 0..<Int(count) {
            let cls: AnyClass = classList[index]
            if class_conformsToProtocol(cls, proto) {
                registrars.append(cls)
            }
        }
        return registrars
    }

    private static func invokeRegisterIfNeeded(on cls: AnyClass) {
        guard let method = class_getClassMethod(cls, registerSelector) else { return }
        let implementation = method_getImplementation(method)
        typealias RegisterFn = @convention(c) (AnyClass, Selector) -> Void
        unsafeBitCast(implementation, to: RegisterFn.self)(cls, registerSelector)
    }
}

/// 把扩展模块 Handler 接到内部 `LampsBridgeHandler`。
final class LampsPluginBridgeHandlerBox: NSObject, LampsBridgeHandler {
    weak var bridge: LampsBridge?
    private let plugin: LampsPluginBridgeHandling

    init(_ plugin: LampsPluginBridgeHandling) {
        self.plugin = plugin
        super.init()
    }

    var supportedMethods: [String] {
        plugin.supportedPluginMethods
    }

    func handle(
        method: String,
        data: [AnyHashable: Any],
        success: LampsBridgeToH5Callback?,
        error: LampsBridgeToH5Callback?
    ) {
        plugin.handlePlugin(method: method, data: data, success: success, error: error)
    }
}
