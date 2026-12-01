#if LampsADAPTER_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
#endif

import Foundation
import AnyThinkSDK

/// Taku 初始化。AppID 取 `channelList.channelAppId`，AppKey 取 `channelList.channelAppKey`。
enum LampsTakuSDKInitializer: LampsSDKInitializing {
    #if DEBUG
    private static var didCheckIntegration = false
    #endif

    static func initialize(
        config: LampsSDKConfig,
        channelAppId: String,
        channelAppKey: String,
        completion: @escaping (Bool, Error?) -> Void
    ) {
        _ = config
        let appID = channelAppId.trimmingCharacters(in: .whitespacesAndNewlines)
        let appKey = channelAppKey.trimmingCharacters(in: .whitespacesAndNewlines)
        // channelList 未下发或 AppID / AppKey 为空时跳过，避免用空参数初始化。
        guard !appID.isEmpty, !appKey.isEmpty else {
            LampsSDKLog.debug("taku init skipped: empty appId or appKey", category: .startup)
            completion(true, nil)
            return
        }

        #if DEBUG
        ATAPI.setLogEnabled(true)
        #endif

        do {
            // ObjC 的 BOOL + NSError ** 在 Swift 里是 throws，失败走 catch。
            // SDK 已初始化时再次调用会直接成功。
            try ATAPI.sharedInstance().start(withAppID: appID, appKey: appKey)
        } catch {
            completion(false, error)
            return
        }

        #if DEBUG
        if !didCheckIntegration {
            didCheckIntegration = true
            ATAPI.integrationChecking()
        }
        #endif
        completion(true, nil)
    }
}

@objc(LampsTakuSDKInitializerRegistrar)
final class LampsTakuSDKInitializerRegistrar: NSObject {
    private static var didRegister = false

    @objc static func registerIfNeeded() {
        guard !didRegister else { return }
        didRegister = true
        LampsSDKAdapterCenter.registerInitializer(channel: .taku, initializer: LampsTakuSDKInitializer.self)
    }
}
