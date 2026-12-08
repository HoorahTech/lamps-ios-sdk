import Foundation
import CoreGraphics

/// 激励渠道。用 config `channelId` 判断（接口下发厂商英文名：CSJ / GDT / NOAH / TAKU / CUSTOM）。
/// 仅 Adapter 跨模块 SPI，宿主普通 import 不可见。
@_spi(LampsAdapter)
public enum LampsRewardChannel: Int {
    case csj = 1
    case gdt = 2
    case noah = 3
    case taku = 4
    case custom = 5

    var name: String {
        switch self {
        case .csj: return "csj"
        case .gdt: return "gdt"
        case .noah: return "noah"
        case .taku: return "taku"
        case .custom: return "custom"
        }
    }

    static func from(channelId: String?) -> LampsRewardChannel? {
        guard let raw = channelId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return nil
        }
        switch raw.uppercased() {
        case "CSJ":
            return .csj
        case "GDT":
            return .gdt
        case "NOAH":
            return .noah
        case "TAKU":
            return .taku
        case "CUSTOM":
            return .custom
        default:
            return nil
        }
    }
}

enum LampsRewardRequestState {
    case unknown
    case success
    case failure
}

/// 单次激励候选素材（由 rewardAdSlots 映射，无 getOther）。
/// 仅 Adapter 跨模块 SPI，宿主普通 import 不可见。
@_spi(LampsAdapter)
public final class LampsRewardAdModel: NSObject {
    let slot: LampsRewardAdSlot
    public let channel: LampsRewardChannel
    /// 同一次激励会话内各渠道、各上报类型共用的 requestId。
    public let requestId: String
    public var price: CGFloat = 0
    public var timeoutMs: Int
    public var userId: String
    /// 场景来源，写入监测 `__FORWARD_SOURCE__`。
    public var forwardSource: String = ""
    var requestState: LampsRewardRequestState = .unknown

    public var slotId: String { slot.slotId }
    public var isPD: Bool { slot.isPD }
    public var isBD: Bool { slot.isBD }

    init(
        slot: LampsRewardAdSlot,
        channel: LampsRewardChannel,
        timeoutMs: Int,
        userId: String,
        requestId: String
    ) {
        self.slot = slot
        self.channel = channel
        self.timeoutMs = timeoutMs
        self.userId = userId
        self.requestId = requestId
        super.init()
    }

    public var adInfo: [AnyHashable: Any] {
        var info: [AnyHashable: Any] = [
            "slot_id": slotId,
            "channel": channel.name,
            "channel_id": slot.channelId,
            "channel_name": slot.channelName,
            "type": slot.type,
            "price": price,
            "increasePrice": price,
            "request_id": requestId
        ]
        if !forwardSource.isEmpty {
            info["forward_source"] = forwardSource
        }
        return info
    }
}
