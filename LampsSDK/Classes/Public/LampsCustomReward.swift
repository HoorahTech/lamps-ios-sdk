import CoreGraphics
import Foundation
import UIKit

/// 宿主自定义激励。请求由宿主自行决定，SDK 不传入代码位、价格或超时。
///
/// 加载、展示和竞价结果都由 SDK 调用下面的方法。展示、发奖、关闭、点击和失败通过 `delegate` 回传。
@objc public protocol LampsCustomRewardAdapting: NSObjectProtocol {
    /// SDK 设置。宿主用它回传加载和展示事件。
    weak var delegate: LampsCustomRewardDelegate? { get set }

    /// 开始宿主自己的激励请求。结束后调用 `customRewardDidFinishLoad`。
    func load()

    /// 本次竞价胜出后展示。`viewController` 是加载时的页面，可能为空。
    /// 成功或失败分别回调 `customRewardDidShow`、`customRewardDidFailToShow`。
    func show(from viewController: UIViewController?)

    /// 可选的竞价胜出通知。`secondPrice` 为第二高价，没有则为 0。
    @objc optional func notifyAuctionWin(secondPrice: CGFloat)

    /// 可选的竞价落败通知。`winnerPrice` 为胜出价，没有胜出方时为 0。
    @objc optional func notifyAuctionLoss(winnerPrice: CGFloat)
}

/// 自定义激励回传。由 SDK 实现，宿主在对应时机调用。
@objc public protocol LampsCustomRewardDelegate: NSObjectProtocol {
    /// 加载结束。`price` 大于 0 时作为本次出价，否则 SDK 使用配置价。
    func customRewardDidFinishLoad(success: Bool, price: CGFloat, error: Error?)

    func customRewardDidShow()

    func customRewardDidFailToShow(_ error: Error?)

    func customRewardDidReceiveReward()

    /// - Parameter hasRewarded: 关闭前是否已经发奖。
    func customRewardDidClose(hasRewarded: Bool)

    func customRewardDidClick()
}
