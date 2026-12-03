#if LampsADAPTER_SEPARATE_MODULE
@_spi(LampsAdapter) import LampsSDK
#endif

import Foundation
import UIKit
import AnyThinkSDK

/// Taku 激励 Adapter。初始化由 `LampsTakuSDKInitializer` 在 `Lamps.start` 完成。价格取缓存广告的预估 eCPM。
final class LampsTakuRewardAdapter: NSObject, LampsRewardAdapting {
    let model: LampsRewardAdModel
    weak var delegate: LampsRewardAdapterDelegate?

    private weak var viewController: UIViewController?
    private var timeoutTimer: DispatchSourceTimer?
    private var startLoadTime = Date()
    private var loadTimeMs = 0
    private var timedOut = false
    private var hasRewarded = false
    private var didShow = false

    init(model: LampsRewardAdModel) {
        self.model = model
        super.init()
    }

    deinit { clearTimer() }

    func load(from viewController: UIViewController?) {
        self.viewController = viewController
        guard !model.slotId.isEmpty else {
            finishLoad(success: false, error: LampsSDKError.invalidConfig("Taku placementID 为空").nsError)
            return
        }

        hasRewarded = false
        startLoadTime = Date()
        startTimer()

        var extra: [AnyHashable: Any] = [:]
        if !model.userId.isEmpty {
            extra[kATAdLoadingExtraUserIDKey] = model.userId
        }
        ATAdManager.shared().loadAD(
            withPlacementID: model.slotId,
            extra: extra,
            delegate: self
        )
    }

    func show() {
        guard !didShow else { return }
        guard let viewController else {
            delegate?.rewardAdapter(self, didFailToShow: LampsSDKError.rewardShowError("Taku 展示控制器为空").nsError)
            return
        }
        let placementID = model.slotId
        ATAdManager.shared().entryRewardedVideoScenario(withPlacementID: placementID, scene: "")
        guard ATAdManager.shared().rewardedVideoReady(forPlacementID: placementID) else {
            delegate?.rewardAdapter(
                self,
                didFailToShow: LampsSDKError.rewardShowError("Taku 激励视频未就绪").nsError
            )
            return
        }
        didShow = true
        let config = ATShowConfig(scene: "", showCustomExt: "")
        ATAdManager.shared().showRewardedVideo(
            withPlacementID: placementID,
            config: config,
            in: viewController,
            delegate: self
        )
    }

    func notifyAuctionWin(secondPrice: CGFloat) {
        _ = secondPrice
    }

    func notifyAuctionLoss(winnerPrice: CGFloat, winner: LampsRewardAdModel?) {
        _ = winnerPrice
        _ = winner
    }
}

private extension LampsTakuRewardAdapter {
    func startTimer() {
        clearTimer()
        timedOut = false
        guard model.timeoutMs > 0 else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + .milliseconds(model.timeoutMs), repeating: .never)
        timer.setEventHandler { [weak self] in self?.handleTimeout() }
        timer.resume()
        timeoutTimer = timer
    }

    func handleTimeout() {
        timedOut = true
        clearTimer()
        loadTimeMs = elapsedMs()
        let error = LampsSDKError.rewardLoadError("Taku 激励请求超时").nsError
        LampsRewardMonitorReporter.reportRM(model: model, isSuccess: false, error: error)
        finishLoad(success: false, error: error)
    }

    func clearTimer() {
        timeoutTimer?.cancel()
        timeoutTimer = nil
    }

    func elapsedMs() -> Int {
        Int((Date().timeIntervalSince1970 - startLoadTime.timeIntervalSince1970) * 1000)
    }

    func finishLoad(success: Bool, error: Error?) {
        clearTimer()
        delegate?.rewardAdapter(self, didFinishLoad: success, error: error)
    }

    /// 加载成功回调不带价格。从就绪缓存里取最高预估 eCPM，人民币按元换成分，对齐穿山甲 / 优量汇。
    func updatePriceFromCache() {
        let ads = ATAdManager.shared().getRewardedVideoValidAds(forPlacementID: model.slotId) ?? []
        let best = ads.map { Self.ecpmFen(from: $0) }.max() ?? 0
        guard best > 0 else { return }
        model.price = best
    }

    static func ecpmFen(from info: [AnyHashable: Any]) -> CGFloat {
        guard let raw = yuanValue(info[kATADDelegateExtraAdSourcePriceKey])
            ?? yuanValue(info["adsource_price"]),
              raw > 0 else { return 0 }
        let currency = (
            stringValue(info[kATADDelegateExtraCurrencyKey])
                ?? stringValue(info["currency"])
                ?? ""
        ).uppercased()
        switch currency {
        case "", "CNY", "RMB":
            // 用十进制乘 100。先转 Double 再乘会得到 740.4589020000001 这类打印值。
            let fen = NSDecimalNumber(decimal: raw * 100).doubleValue
            return CGFloat(fen)
        default:
            LampsSDKLog.debug(
                "taku price skipped currency=\(currency) ecpm=\(raw)",
                category: .reward
            )
            return 0
        }
    }

    /// 按原始十进制解析。`Decimal(Double)` 会先吃进二进制误差，所以走字符串。
    static func yuanValue(_ value: Any?) -> Decimal? {
        let text: String?
        if let raw = value as? String {
            text = raw
        } else if let number = value as? NSNumber {
            text = number.stringValue
        } else {
            text = nil
        }
        guard let text else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func stringValue(_ value: Any?) -> String? {
        if let text = value as? String {
            return text
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }

    func matches(_ placementID: String) -> Bool {
        placementID == model.slotId
    }
}

extension LampsTakuRewardAdapter: ATRewardedVideoDelegate {
    func didFinishLoadingAD(withPlacementID placementID: String) {
        guard matches(placementID), !timedOut else { return }
        loadTimeMs = elapsedMs()
        updatePriceFromCache()
        LampsRewardMonitorReporter.reportRM(model: model, isSuccess: true)
        finishLoad(success: true, error: nil)
    }

    func didFailToLoadAD(withPlacementID placementID: String, error: Error) {
        guard matches(placementID), !timedOut else { return }
        loadTimeMs = elapsedMs()
        LampsRewardMonitorReporter.reportRM(model: model, isSuccess: false, error: error)
        finishLoad(success: false, error: error)
    }

    func rewardedVideoDidStartPlaying(forPlacementID placementID: String, extra: [AnyHashable: Any]) {
        guard matches(placementID) else { return }
        LampsRewardMonitorReporter.reportPM(model: model)
        delegate?.rewardAdapterDidShow(self)
    }

    func rewardedVideoDidEndPlaying(forPlacementID placementID: String, extra: [AnyHashable: Any]) {}

    func rewardedVideoDidClick(forPlacementID placementID: String, extra: [AnyHashable: Any]) {
        guard matches(placementID) else { return }
        LampsRewardMonitorReporter.reportCM(model: model)
        delegate?.rewardAdapterDidClick(self)
    }

    func rewardedVideoDidClose(forPlacementID placementID: String, rewarded: Bool, extra: [AnyHashable: Any]) {
        guard matches(placementID) else { return }
        if rewarded {
            hasRewarded = true
        }
        delegate?.rewardAdapterDidClose(self, hasRewarded: hasRewarded)
    }

    func rewardedVideoDidRewardSuccess(forPlacemenID placementID: String, extra: [AnyHashable: Any]) {
        notifyReward(placementID)
    }

    func onRewardedSuccessRetry(forPlacemenID placementID: String, extra: [AnyHashable: Any]?) {
        notifyReward(placementID)
    }

    private func notifyReward(_ placementID: String) {
        guard matches(placementID), !hasRewarded else { return }
        hasRewarded = true
        delegate?.rewardAdapterDidReceiveReward(self)
    }

    func rewardedVideoDidFailToPlay(forPlacementID placementID: String, error: Error, extra: [AnyHashable: Any]) {
        guard matches(placementID) else { return }
        delegate?.rewardAdapter(self, didFailToShow: error)
    }
}

@objc(LampsTakuRewardAdapterRegistrar)
final class LampsTakuRewardAdapterRegistrar: NSObject {
    private static var didRegister = false

    @objc static func registerIfNeeded() {
        guard !didRegister else { return }
        didRegister = true
        LampsSDKAdapterCenter.register(channel: .taku) { LampsTakuRewardAdapter(model: $0) }
    }
}
