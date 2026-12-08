import CoreGraphics
import Foundation
import UIKit

/// 把宿主自定义激励接进内部 `LampsRewardAdapting`。不向宿主传递代码位或请求参数。
final class LampsCustomRewardAdapter: NSObject, LampsRewardAdapting {
    let model: LampsRewardAdModel
    weak var delegate: LampsRewardAdapterDelegate?

    private let host: LampsCustomRewardAdapting
    private weak var viewController: UIViewController?
    private var timeoutTimer: DispatchSourceTimer?
    private var timedOut = false
    private var loadSettled = false
    private var didReportShow = false

    init(model: LampsRewardAdModel, host: LampsCustomRewardAdapting) {
        self.model = model
        self.host = host
        super.init()
        host.delegate = self
    }

    deinit { clearTimer() }

    func load(from viewController: UIViewController?) {
        self.viewController = viewController
        startTimer()
        host.load()
    }

    func show() {
        host.show(from: viewController)
    }

    func notifyAuctionWin(secondPrice: CGFloat) {
        host.notifyAuctionWin?(secondPrice: secondPrice)
    }

    func notifyAuctionLoss(winnerPrice: CGFloat, winner: LampsRewardAdModel?) {
        _ = winner
        host.notifyAuctionLoss?(winnerPrice: winnerPrice)
    }
}

extension LampsCustomRewardAdapter: LampsCustomRewardDelegate {
    func customRewardDidFinishLoad(success: Bool, price: CGFloat, error: Error?) {
        onMain { [weak self] in
            guard let self, !self.timedOut, !self.loadSettled else { return }
            if price > 0 {
                self.model.price = price
            }
            let resolvedError: Error? = {
                guard !success, error == nil else { return error }
                return LampsSDKError.rewardLoadError("自定义激励加载失败").nsError
            }()
            LampsRewardMonitorReporter.reportRM(model: self.model, isSuccess: success, error: resolvedError)
            self.finishLoad(success: success, error: resolvedError)
        }
    }

    func customRewardDidShow() {
        onMain { [weak self] in
            guard let self, !self.didReportShow else { return }
            self.didReportShow = true
            LampsRewardMonitorReporter.reportPM(model: self.model)
            self.delegate?.rewardAdapterDidShow(self)
        }
    }

    func customRewardDidFailToShow(_ error: Error?) {
        onMain { [weak self] in
            guard let self else { return }
            self.delegate?.rewardAdapter(
                self,
                didFailToShow: error ?? LampsSDKError.rewardShowError("自定义激励展示失败").nsError
            )
        }
    }

    func customRewardDidReceiveReward() {
        onMain { [weak self] in
            guard let self else { return }
            self.delegate?.rewardAdapterDidReceiveReward(self)
        }
    }

    func customRewardDidClose(hasRewarded: Bool) {
        onMain { [weak self] in
            guard let self else { return }
            self.delegate?.rewardAdapterDidClose(self, hasRewarded: hasRewarded)
        }
    }

    func customRewardDidClick() {
        onMain { [weak self] in
            guard let self else { return }
            LampsRewardMonitorReporter.reportCM(model: self.model)
            self.delegate?.rewardAdapterDidClick(self)
        }
    }
}

private extension LampsCustomRewardAdapter {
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
        guard !loadSettled else { return }
        timedOut = true
        clearTimer()
        let error = LampsSDKError.rewardLoadError("自定义激励请求超时").nsError
        LampsRewardMonitorReporter.reportRM(model: model, isSuccess: false, error: error)
        finishLoad(success: false, error: error)
    }

    func clearTimer() {
        timeoutTimer?.cancel()
        timeoutTimer = nil
    }

    func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    func finishLoad(success: Bool, error: Error?) {
        clearTimer()
        loadSettled = true
        delegate?.rewardAdapter(self, didFinishLoad: success, error: error)
    }
}

enum LampsCustomRewardRegistry {
    private static var factory: (() -> LampsCustomRewardAdapting)?
    private static let lock = NSLock()

    static func register(_ factory: @escaping () -> LampsCustomRewardAdapting) {
        lock.lock()
        self.factory = factory
        lock.unlock()
        LampsSDKAdapterCenter.register(channel: .custom) { model in
            LampsCustomRewardAdapter(model: model, host: makeAdapter())
        }
    }

    private static func makeAdapter() -> LampsCustomRewardAdapting {
        lock.lock()
        let factory = factory
        lock.unlock()
        return factory?() ?? LampsMissingCustomRewardAdapter()
    }
}

/// 工厂缺失时的占位。正常注册后不会用到，避免 maker 拿到空实现时崩溃。
private final class LampsMissingCustomRewardAdapter: NSObject, LampsCustomRewardAdapting {
    weak var delegate: LampsCustomRewardDelegate?

    func load() {
        delegate?.customRewardDidFinishLoad(
            success: false,
            price: 0,
            error: LampsSDKError.rewardLoadError("未注册自定义激励 Adapter").nsError
        )
    }

    func show(from viewController: UIViewController?) {
        _ = viewController
        delegate?.customRewardDidFailToShow(
            LampsSDKError.rewardShowError("未注册自定义激励 Adapter").nsError
        )
    }
}
