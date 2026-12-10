import UIKit
import LampsSDK
import BUAdSDK
import GDTMobSDK

extension Notification.Name {
    static let lampsMockCustomRewardLogDidChange = Notification.Name("lampsMockCustomRewardLogDidChange")
}

enum LAMPSSDKMockCustomRewardSource: String {
    case csj
    case gdt

    var title: String {
        switch self {
        case .csj: return "穿山甲"
        case .gdt: return "优量汇"
        }
    }
}

/// Demo 里用穿山甲或优量汇激励实现宿主自定义激励。点模拟页的注册后才挂到 SDK。
enum LAMPSSDKMockCustomReward {
    private(set) static var isRegistered = false

    static func register() {
        let settings = LAMPSSDKMockCustomRewardSettings.shared
        Lamps.registerCustomRewardAdapter {
            LAMPSSDKMockCustomRewardAdapter()
        }
        isRegistered = true
        LAMPSSDKMockCustomRewardLog.append(
            "registerCustomRewardAdapter source=\(settings.source.title) slotId=\(settings.slotId)"
        )
    }
}

/// 当前渠道的代码位。穿山甲只走 PD 客户端加载，优量汇走 `loadAd`。
final class LAMPSSDKMockCustomRewardSettings {
    static let shared = LAMPSSDKMockCustomRewardSettings()
    static let defaultCSJSlotId = "988596688"
    static let defaultGDTSlotId = "6337734980787733"

    private let defaults = UserDefaults.standard
    private let sourceKey = "lamps.demo.mockCustomReward.source"
    private let csjSlotIdKey = "lamps.demo.mockCustomReward.slotId"
    private let gdtSlotIdKey = "lamps.demo.mockCustomReward.gdtSlotId"

    var source: LAMPSSDKMockCustomRewardSource {
        get {
            let raw = defaults.string(forKey: sourceKey) ?? ""
            return LAMPSSDKMockCustomRewardSource(rawValue: raw) ?? .csj
        }
        set { defaults.set(newValue.rawValue, forKey: sourceKey) }
    }

    var csjSlotId: String {
        get { storedSlot(csjSlotIdKey, fallback: Self.defaultCSJSlotId) }
        set { defaults.set(normalized(newValue), forKey: csjSlotIdKey) }
    }

    var gdtSlotId: String {
        get { storedSlot(gdtSlotIdKey, fallback: Self.defaultGDTSlotId) }
        set { defaults.set(normalized(newValue), forKey: gdtSlotIdKey) }
    }

    var slotId: String {
        get { source == .gdt ? gdtSlotId : csjSlotId }
        set {
            if source == .gdt {
                gdtSlotId = newValue
            } else {
                csjSlotId = newValue
            }
        }
    }

    private func storedSlot(_ key: String, fallback: String) -> String {
        let stored = defaults.string(forKey: key)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? fallback : stored
    }

    private func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum LAMPSSDKMockCustomRewardLog {
    private(set) static var lines: [String] = []

    static func append(_ message: String) {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        lines.append("[\(stamp)] \(message)")
        if lines.count > 80 {
            lines.removeFirst(lines.count - 80)
        }
        NSLog("[LampsSDK Demo][CustomAdapter] %@", message)
        NotificationCenter.default.post(name: .lampsMockCustomRewardLogDidChange, object: nil)
    }

    static func clear() {
        lines.removeAll()
        NotificationCenter.default.post(name: .lampsMockCustomRewardLogDidChange, object: nil)
    }

    static var text: String {
        lines.isEmpty ? "还没有事件" : lines.joined(separator: "\n")
    }
}

/// 用穿山甲或优量汇激励视频承接 `LampsCustomRewardAdapting`。渠道和代码位在加载时读取。
final class LAMPSSDKMockCustomRewardAdapter: NSObject, LampsCustomRewardAdapting {
    weak var delegate: LampsCustomRewardDelegate?

    private var expressAd: BUNativeExpressRewardedVideoAd?
    private var gdtAd: GDTRewardVideoAd?
    private var gdtPrice: CGFloat = 0
    private var loadFinished = false
    private var didShow = false
    private var didReward = false
    private let source = LAMPSSDKMockCustomRewardSettings.shared.source
    private let slotId = LAMPSSDKMockCustomRewardSettings.shared.slotId

    func load() {
        guard !slotId.isEmpty else {
            LAMPSSDKMockCustomRewardLog.append("load skipped: \(source.title) slotId 为空")
            finishLoad(success: false, price: 0, error: Self.makeError("\(source.title) slotId 为空"))
            return
        }
        switch source {
        case .csj:
            loadCSJ()
        case .gdt:
            loadGDT()
        }
    }

    func show(from viewController: UIViewController?) {
        LAMPSSDKMockCustomRewardLog.append("show source=\(source.title) slotId=\(slotId)")
        DispatchQueue.main.async { [weak self] in
            self?.presentAd(from: viewController)
        }
    }

    func notifyAuctionWin(secondPrice: CGFloat) {
        LAMPSSDKMockCustomRewardLog.append("竞价胜出 secondPrice=\(secondPrice)")
        guard source == .gdt, let gdtAd else { return }
        var winInfo: [AnyHashable: Any] = [
            "expectCostPrice": NSNumber(value: Int(max(gdtPrice, 0)))
        ]
        if secondPrice > 0 {
            winInfo["highestLossPrice"] = NSNumber(value: Int(secondPrice))
        }
        gdtAd.sendWinNotification(withInfo: winInfo)
    }

    func notifyAuctionLoss(winnerPrice: CGFloat) {
        LAMPSSDKMockCustomRewardLog.append("竞价落败 winnerPrice=\(winnerPrice)")
        guard source == .gdt, let gdtAd else { return }
        var lossInfo: [AnyHashable: Any] = [
            "lossReason": NSNumber(value: GDTAdBiddingLossReason.lowPrice.rawValue),
            "adnId": "2"
        ]
        if winnerPrice > 0 {
            lossInfo["winPrice"] = NSNumber(value: Int(winnerPrice))
        }
        gdtAd.sendLossNotification(withInfo: lossInfo)
    }

    private func loadCSJ() {
        LAMPSSDKMockCustomRewardLog.append("PD loadData slotId=\(slotId)")
        let rewardedModel = BURewardedVideoModel()
        let ad = BUNativeExpressRewardedVideoAd(slotID: slotId, rewardedVideoModel: rewardedModel)
        ad.delegate = self
        expressAd = ad
        ad.loadData()
    }

    private func loadGDT() {
        LAMPSSDKMockCustomRewardLog.append("GDT loadAd slotId=\(slotId)")
        let options = GDTServerSideVerificationOptions()
        let ad = GDTRewardVideoAd(placementId: slotId)
        ad.delegate = self
        ad.videoMuted = false
        ad.serverSideVerificationOptions = options
        gdtAd = ad
        ad.load()
    }

    private func presentAd(from viewController: UIViewController?) {
        guard let presenter = Self.presenter(from: viewController) else {
            failToShow("没有可展示的页面")
            return
        }
        switch source {
        case .csj:
            guard let expressAd else {
                failToShow("穿山甲激励未加载")
                return
            }
            if !expressAd.show(fromRootViewController: presenter) {
                failToShow("穿山甲激励展示失败")
            }
        case .gdt:
            guard let gdtAd else {
                failToShow("elegate.激励未加载")
                return
            }
            if !gdtAd.show(fromRootViewController: presenter) {
                failToShow("优量汇激励展示失败")
            }
        }
    }

    private func failToShow(_ message: String) {
        guard !didShow else { return }
        didShow = true
        LAMPSSDKMockCustomRewardLog.append("customRewardDidFailToShow \(message)")
        delegate?.customRewardDidFailToShow(Self.makeError(message))
    }

    private func finishLoad(success: Bool, price: CGFloat, error: Error?) {
        guard !loadFinished else { return }
        loadFinished = true
        let detail = error?.localizedDescription ?? ""
        LAMPSSDKMockCustomRewardLog.append(
            "customRewardDidFinishLoad success=\(success) price=\(price) \(detail)"
        )
        delegate?.customRewardDidFinishLoad(success: success, price: price, error: error)
    }

    private func price(from ad: BUNativeExpressRewardedVideoAd) -> CGFloat {
        guard let mediaExt = ad.mediaExt as? [AnyHashable: Any] else { return 0 }
        if let number = mediaExt["price"] as? NSNumber {
            return CGFloat(truncating: number)
        }
        if let text = mediaExt["price"] as? String, let value = Double(text) {
            return CGFloat(value)
        }
        if let number = mediaExt["ecpm"] as? NSNumber {
            return CGFloat(truncating: number)
        }
        return 0
    }

    private static func presenter(from viewController: UIViewController?) -> UIViewController? {
        var current = viewController ?? topViewController()
        while let presented = current?.presentedViewController {
            current = presented
        }
        return current
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        let root = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        return deepest(root)
    }

    private static func deepest(_ viewController: UIViewController?) -> UIViewController? {
        if let navigation = viewController as? UINavigationController {
            return deepest(navigation.visibleViewController)
        }
        if let tab = viewController as? UITabBarController {
            return deepest(tab.selectedViewController)
        }
        if let presented = viewController?.presentedViewController {
            return deepest(presented)
        }
        return viewController
    }

    private static func makeError(_ message: String) -> NSError {
        NSError(
            domain: "LampsDemoMockCustomReward",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }
}

extension LAMPSSDKMockCustomRewardAdapter: BUNativeExpressRewardedVideoAdDelegate {
    func nativeExpressRewardedVideoAdDidLoad(_ rewardedVideoAd: BUNativeExpressRewardedVideoAd) {
        let sdkPrice = price(from: rewardedVideoAd)
        DispatchQueue.main.async { [weak self] in
            self?.finishLoad(success: true, price: sdkPrice, error: nil)
        }
    }

    func nativeExpressRewardedVideoAd(
        _ rewardedVideoAd: BUNativeExpressRewardedVideoAd,
        didFailWithError error: Error?
    ) {
        DispatchQueue.main.async { [weak self] in
            self?.finishLoad(
                success: false,
                price: 0,
                error: error ?? Self.makeError("穿山甲激励加载失败")
            )
        }
    }

    func nativeExpressRewardedVideoAdViewRenderFail(
        _ rewardedVideoAd: BUNativeExpressRewardedVideoAd,
        error: Error?
    ) {
        DispatchQueue.main.async { [weak self] in
            self?.failToShow(error?.localizedDescription ?? "穿山甲激励渲染失败")
        }
    }

    func nativeExpressRewardedVideoAdDidVisible(_ rewardedVideoAd: BUNativeExpressRewardedVideoAd) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.didShow else { return }
            self.didShow = true
            LAMPSSDKMockCustomRewardLog.append("customRewardDidShow")
            self.delegate?.customRewardDidShow()
        }
    }

    func nativeExpressRewardedVideoAdDidClick(_ rewardedVideoAd: BUNativeExpressRewardedVideoAd) {
        DispatchQueue.main.async { [weak self] in
            LAMPSSDKMockCustomRewardLog.append("customRewardDidClick")
            self?.delegate?.customRewardDidClick()
        }
    }

    func nativeExpressRewardedVideoAdServerRewardDidSucceed(
        _ rewardedVideoAd: BUNativeExpressRewardedVideoAd,
        verify: Bool
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.didReward else { return }
            self.didReward = true
            LAMPSSDKMockCustomRewardLog.append("customRewardDidReceiveReward verify=\(verify)")
            self.delegate?.customRewardDidReceiveReward()
        }
    }

    func nativeExpressRewardedVideoAdDidClose(_ rewardedVideoAd: BUNativeExpressRewardedVideoAd) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            LAMPSSDKMockCustomRewardLog.append("customRewardDidClose hasRewarded=\(self.didReward)")
            self.delegate?.customRewardDidClose(hasRewarded: self.didReward)
            self.expressAd = nil
        }
    }
}

extension LAMPSSDKMockCustomRewardAdapter: GDTRewardedVideoAdDelegate {
    func gdt_rewardVideoAdDidLoad(_ rewardedVideoAd: GDTRewardVideoAd) {
        let ecpm = rewardedVideoAd.eCPM()
        let sdkPrice: CGFloat = ecpm > 0 ? CGFloat(ecpm) : 0
        DispatchQueue.main.async { [weak self] in
            self?.gdtPrice = sdkPrice
            self?.finishLoad(success: true, price: sdkPrice, error: nil)
        }
    }

    func gdt_rewardVideoAd(_ rewardedVideoAd: GDTRewardVideoAd, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.loadFinished {
                self.failToShow(error.localizedDescription)
                return
            }
            self.finishLoad(success: false, price: 0, error: error)
        }
    }

    func gdt_rewardVideoAdDidExposed(_ rewardedVideoAd: GDTRewardVideoAd) {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.didShow else { return }
            self.didShow = true
            LAMPSSDKMockCustomRewardLog.append("customRewardDidShow")
            self.delegate?.customRewardDidShow()
        }
    }

    func gdt_rewardVideoAdDidClicked(_ rewardedVideoAd: GDTRewardVideoAd) {
        DispatchQueue.main.async { [weak self] in
            LAMPSSDKMockCustomRewardLog.append("customRewardDidClick")
            self?.delegate?.customRewardDidClick()
        }
    }

    func gdt_rewardVideoAdDidRewardEffective(_ rewardedVideoAd: GDTRewardVideoAd, info: [AnyHashable: Any]) {
        DispatchQueue.main.async { [weak self] in
            self?.reportReward()
        }
    }

    func gdt_rewardVideoAdDidClose(_ rewardedVideoAd: GDTRewardVideoAd) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            LAMPSSDKMockCustomRewardLog.append("customRewardDidClose hasRewarded=\(self.didReward)")
            self.delegate?.customRewardDidClose(hasRewarded: self.didReward)
            self.gdtAd = nil
        }
    }

    private func reportReward() {
        guard !didReward else { return }
        didReward = true
        LAMPSSDKMockCustomRewardLog.append("customRewardDidReceiveReward")
        delegate?.customRewardDidReceiveReward()
    }
}

/// 填写穿山甲代码位，注册后由激励流程拉起真实广告。
final class LAMPSSDKMockCustomRewardDebugViewController: UIViewController, UITextFieldDelegate {
    private let settings = LAMPSSDKMockCustomRewardSettings.shared

    private let registerStatusLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 15)
        label.textColor = .darkGray
        return label
    }()

    private lazy var sourceControl: UISegmentedControl = {
        let control = UISegmentedControl(items: [
            LAMPSSDKMockCustomRewardSource.csj.title,
            LAMPSSDKMockCustomRewardSource.gdt.title
        ])
        control.selectedSegmentIndex = settings.source == .gdt ? 1 : 0
        control.addTarget(self, action: #selector(sourceChanged), for: .valueChanged)
        return control
    }()

    private lazy var slotField = makeField(text: settings.slotId, placeholder: slotPlaceholder)

    private let logView: UITextView = {
        let view = UITextView()
        view.isEditable = false
        view.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        view.textColor = .darkGray
        view.backgroundColor = UIColor(red: 0.96, green: 0.96, blue: 0.97, alpha: 1)
        view.layer.cornerRadius = 8
        view.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8)
        return view
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "模拟 Custom Adapter"
        view.backgroundColor = .white

        let hint = UILabel()
        hint.numberOfLines = 0
        hint.font = .systemFont(ofSize: 13)
        hint.textColor = .darkGray
        hint.text = "选择穿山甲或优量汇后填写对应代码位，再点注册。穿山甲默认 988596688，只走 PD 客户端加载。优量汇走 loadAd，竞胜和竞败会回告给优量汇。超时由 SDK 管理。广告回传价格大于 0 时作为本次出价，否则使用配置价。"

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        view.addSubview(scroll)

        let stack = UIStackView(arrangedSubviews: [
            hint,
            sourceControl,
            makeRow(title: "slotId", control: slotField),
            makeButton(title: "注册 Custom Adapter", action: #selector(registerAdapter)),
            registerStatusLabel,
            makeSectionTitle("事件日志"),
            logView,
            makeButton(title: "清空日志", action: #selector(clearLog))
        ])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 16
        scroll.addSubview(stack)

        logView.heightAnchor.constraint(equalToConstant: 240).isActive = true
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24)
        ])
        reloadRegisterStatus()
        reloadLog()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reloadLog),
            name: .lampsMockCustomRewardLogDidChange,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveFields()
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        saveFields()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    @objc private func finishEditing() {
        view.endEditing(true)
    }

    private var slotPlaceholder: String {
        settings.source == .gdt ? "优量汇广告位" : "穿山甲代码位"
    }

    private func saveFields() {
        settings.slotId = slotField.text ?? ""
    }

    @objc private func sourceChanged() {
        saveFields()
        settings.source = sourceControl.selectedSegmentIndex == 1 ? .gdt : .csj
        slotField.text = settings.slotId
        slotField.placeholder = slotPlaceholder
        reloadRegisterStatus()
    }

    @objc private func registerAdapter() {
        saveFields()
        guard !settings.slotId.isEmpty else {
            registerStatusLabel.text = "请先填写 slotId"
            return
        }
        LAMPSSDKMockCustomReward.register()
        reloadRegisterStatus()
    }

    private func reloadRegisterStatus() {
        let slot = settings.slotId.isEmpty ? "未填写" : settings.slotId
        let state = LAMPSSDKMockCustomReward.isRegistered ? "已注册" : "未注册"
        registerStatusLabel.text = "当前：\(state)，\(settings.source.title) slotId \(slot)"
    }

    @objc private func clearLog() {
        LAMPSSDKMockCustomRewardLog.clear()
    }

    @objc private func reloadLog() {
        logView.text = LAMPSSDKMockCustomRewardLog.text
        let length = (logView.text as NSString).length
        guard length > 0 else { return }
        logView.scrollRangeToVisible(NSRange(location: length - 1, length: 1))
    }

    private func makeField(text: String, placeholder: String) -> UITextField {
        let field = UITextField()
        field.text = text
        field.placeholder = placeholder
        field.borderStyle = .roundedRect
        field.keyboardType = .numberPad
        field.font = .monospacedDigitSystemFont(ofSize: 16, weight: .regular)
        field.delegate = self
        field.widthAnchor.constraint(equalToConstant: 180).isActive = true
        let toolbar = UIToolbar()
        toolbar.sizeToFit()
        toolbar.items = [
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(finishEditing))
        ]
        field.inputAccessoryView = toolbar
        return field
    }

    private func makeRow(title: String, control: UIView) -> UIView {
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 16)
        label.textColor = .black
        let row = UIStackView(arrangedSubviews: [label, control])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalSpacing
        return row
    }

    private func makeSectionTitle(_ title: String) -> UILabel {
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.textColor = .black
        return label
    }

    private func makeButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16)
        button.backgroundColor = UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        button.layer.cornerRadius = 8
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }
}
