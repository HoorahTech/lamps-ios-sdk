import Foundation
import CoreGraphics

/// `/v1/lamps/config` 返回的 data。仅 SDK 内部使用。
@objcMembers
final class LampsRemoteConfig: NSObject {
    var rewardAdSlots: [LampsRewardAdSlot] = []
    var channelList: [LampsAdChannel] = []
    var token: String = ""
    var clientIp: String = ""
    /// 配置接口下发的客户端 ID。请求头 `L-CID` 与 `bridgeReady.cid` 都用它。
    var cid: String = ""
    var monitorLinks: LampsMonitorLinks = LampsMonitorLinks()
    /// 接口下发的游戏中心 H5 地址。
    var gameCenterPage: String = ""
    /// 接口下发的游戏页 H5 地址模板，用 `__GAMEID__` 占位，例如
    /// `https://www.hoorahgo.com/mg/index.html#/play?gameId=__GAMEID__&inClient=Y`。
    var gamePlayPageTemplate: String = ""
    /// Config 接口刷新间隔，单位秒。未下发或小于等于 0 时为 5 分钟。
    var autoReloadTime: TimeInterval = 5 * 60
    /// 激励视频单渠道加载超时，单位秒。未下发、非数字或小于等于 0 时为 2 秒。
    var adTimeoutTime: TimeInterval = LampsRemoteConfig.defaultAdTimeoutTime

    /// 未下发 `adTimeoutTime` 时的激励加载超时。
    static let defaultAdTimeoutTime: TimeInterval = 2

    /// `adTimeoutTime` 换成毫秒，供各渠道加载计时使用。
    var adTimeoutMs: Int {
        max(1, Int((adTimeoutTime * 1000).rounded()))
    }

    static func parse(from data: [String: Any]?) -> LampsRemoteConfig? {
        guard let data = data else { return nil }
        let config = LampsRemoteConfig()
        if let slots = data["rewardAdSlots"] as? [[String: Any]] {
            config.rewardAdSlots = slots.compactMap { LampsRewardAdSlot.parse(from: $0) }
        }
        if let channels = data["channelList"] as? [[String: Any]] {
            config.channelList = channels.compactMap { LampsAdChannel.parse(from: $0) }
        }
        config.token = LampsJSONValue.stringValue(data["token"])
        config.clientIp = LampsJSONValue.stringValue(data["clientIp"])
        config.cid = LampsJSONValue.stringValue(data["cid"])
        config.gameCenterPage = LampsJSONValue.stringValue(data["gameCenterPage"])
        config.gamePlayPageTemplate = LampsJSONValue.stringValue(data["gamePlayPageTemplate"])
        let reloadSeconds = LampsJSONValue.intValue(data["autoReloadTime"])
        if reloadSeconds > 0 {
            config.autoReloadTime = TimeInterval(reloadSeconds)
        }
        if let timeoutSeconds = LampsJSONValue.doubleValue(data["adTimeoutTime"]), timeoutSeconds > 0 {
            config.adTimeoutTime = timeoutSeconds
        }
        if let links = data["monitorLinks"] as? [String: Any] {
            config.monitorLinks = LampsMonitorLinks.parse(from: links)
        }
        return config
    }

    func channelAppId(for channel: LampsRewardChannel) -> String {
        channelValue(for: channel) { $0.channelAppId }
    }

    func channelAppKey(for channel: LampsRewardChannel) -> String {
        channelValue(for: channel) { $0.channelAppKey }
    }

    private func channelValue(for channel: LampsRewardChannel, _ pick: (LampsAdChannel) -> String) -> String {
        let value = channelList.first {
            LampsRewardChannel.from(channelId: $0.channelId) == channel
        }.map(pick) ?? ""
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

@objcMembers
final class LampsRewardAdSlot: NSObject {
    /// 代码位 ID
    var slotId: String = ""
    /// 类型：BD、PD
    var type: String = ""
    var channelName: String = ""
    /// 厂商英文名：`CSJ` / `GDT` / `NOAH` / `TAKU` / `CUSTOM`。
    var channelId: String = ""
    /// 接口下发价格；创建 model 时先写入，SDK 回传价 > 0 时覆盖。
    var price: CGFloat = 0

    /// 是否定价位。
    var isPD: Bool {
        type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "PD"
    }

    /// 是否服务端竞价位。
    var isBD: Bool {
        type.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "BD"
    }

    static func parse(from dict: [String: Any]) -> LampsRewardAdSlot? {
        let slot = LampsRewardAdSlot()
        slot.slotId = LampsJSONValue.stringValue(dict["slotId"])
        slot.type = LampsJSONValue.stringValue(dict["type"])
        slot.channelName = LampsJSONValue.stringValue(dict["channelName"])
        slot.channelId = LampsJSONValue.stringValue(dict["channelId"])
        slot.price = cgFloatValue(dict["price"])
        return slot
    }

    private static func cgFloatValue(_ value: Any?) -> CGFloat {
        if let number = value as? NSNumber { return CGFloat(truncating: number) }
        if let text = value as? String, let double = Double(text) { return CGFloat(double) }
        return 0
    }
}

@objcMembers
final class LampsAdChannel: NSObject {
    var channelName: String = ""
    /// 厂商英文名：`CSJ` / `GDT` / `NOAH` / `TAKU` / `CUSTOM`。
    var channelId: String = ""
    /// 对应广告 SDK 的 AppId。Taku 用它做 AppID。
    var channelAppId: String = ""
    /// 对应广告 SDK 的 AppKey。Taku 初始化需要，其它渠道可空。
    var channelAppKey: String = ""

    static func parse(from dict: [String: Any]) -> LampsAdChannel? {
        let channel = LampsAdChannel()
        channel.channelName = LampsJSONValue.stringValue(dict["channelName"])
        channel.channelId = LampsJSONValue.stringValue(dict["channelId"])
        channel.channelAppId = LampsJSONValue.stringValue(dict["channelAppId"])
        channel.channelAppKey = LampsJSONValue.stringValue(dict["channelAppKey"])
        guard !channel.channelId.isEmpty else { return nil }
        return channel
    }
}

@objcMembers
final class LampsMonitorLinks: NSObject {
    var rm: [String] = []
    var pm: [String] = []
    var cm: [String] = []
    var dm: [String] = []
    var wm: [String] = []

    static func parse(from dict: [String: Any]) -> LampsMonitorLinks {
        let links = LampsMonitorLinks()
        links.rm = stringArray(dict["rm"])
        links.pm = stringArray(dict["pm"])
        links.cm = stringArray(dict["cm"])
        links.dm = stringArray(dict["dm"])
        links.wm = stringArray(dict["wm"])
        return links
    }

    private static func stringArray(_ value: Any?) -> [String] {
        guard let list = value as? [Any] else { return [] }
        return list.compactMap { item -> String? in
            if let text = item as? String {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }
            if let number = item as? NSNumber {
                return number.stringValue
            }
            return nil
        }
    }
}
