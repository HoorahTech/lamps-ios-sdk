import Foundation

@_spi(LampsAdapter)
public typealias LampsRewardAdapterMaker = (LampsRewardAdModel) -> LampsRewardAdapting

/// 广告 SDK Adapter / Initializer 注册中心（不放在 Reward 目录）。
/// 仅 Adapter 跨模块 SPI，宿主普通 import 不可见。
@_spi(LampsAdapter)
public enum LampsSDKAdapterCenter {
    private static var makers: [LampsRewardChannel: LampsRewardAdapterMaker] = [:]
    private static var initializers: [LampsRewardChannel: LampsSDKInitializing.Type] = [:]
    private static let lock = NSLock()

    public static func register(channel: LampsRewardChannel, maker: @escaping LampsRewardAdapterMaker) {
        lock.lock()
        makers[channel] = maker
        lock.unlock()
        LampsSDKLog.debug("adapter registered: \(channel.name)", category: .startup)
    }

    public static func registerInitializer(channel: LampsRewardChannel, initializer: LampsSDKInitializing.Type) {
        lock.lock()
        initializers[channel] = initializer
        lock.unlock()
        LampsSDKLog.debug("sdk initializer registered: \(channel.name)", category: .startup)
    }

    static func isAvailable(_ channel: LampsRewardChannel) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return makers[channel] != nil
    }

    static func makeAdapter(model: LampsRewardAdModel) -> LampsRewardAdapting? {
        lock.lock()
        let maker = makers[model.channel]
        lock.unlock()
        return maker?(model)
    }

    static func initializeSDKs(config: LampsSDKConfig, completion: @escaping () -> Void) {
        lock.lock()
        let pairs = initializers.map { ($0.key, $0.value) }
        lock.unlock()
        guard !pairs.isEmpty else {
            completion()
            return
        }
        let group = DispatchGroup()
        for (channel, initializer) in pairs {
            guard shouldInitialize(channel, config: config) else {
                LampsSDKLog.debug("sdk init skipped by host config: \(channel.name)", category: .startup)
                continue
            }
            group.enter()
            let channelAppId = Lamps.remoteConfig?.channelAppId(for: channel) ?? ""
            let channelAppKey = Lamps.remoteConfig?.channelAppKey(for: channel) ?? ""
            initializer.initialize(
                config: config,
                channelAppId: channelAppId,
                channelAppKey: channelAppKey
            ) { success, error in
                if success {
                    LampsSDKLog.debug("sdk init ok: \(channel.name)", category: .startup)
                } else {
                    LampsSDKLog.debug(
                        "sdk init fail: \(channel.name) \(error?.localizedDescription ?? "")",
                        category: .startup
                    )
                }
                group.leave()
            }
        }
        group.notify(queue: .main, execute: completion)
    }

    private static func shouldInitialize(_ channel: LampsRewardChannel, config: LampsSDKConfig) -> Bool {
        switch channel {
        case .csj:
            return config.initializeCSJEnabled
        case .gdt:
            return config.initializeYlhEnabled
        case .noah:
            return config.initializeNoahEnabled
        case .taku:
            return config.initializeTakuEnabled
        case .custom:
            return false
        }
    }
}
