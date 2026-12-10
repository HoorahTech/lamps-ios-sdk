import UIKit

/// 每个 WebView 独立持有。只改变水平布局，不消费安全区、不重建网页。
final class LampsWebWidthLayout {
    private weak var container: UIView?
    private let fullWidth: NSLayoutConstraint
    private let limitedWidth: NSLayoutConstraint
    private(set) var enabled = false

    init(webView: UIView, container: UIView) {
        self.container = container
        fullWidth = webView.widthAnchor.constraint(equalTo: container.widthAnchor)
        limitedWidth = webView.widthAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            webView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            fullWidth
        ])
    }

    func setEnabled(_ enabled: Bool) {
        guard self.enabled != enabled else { return }
        self.enabled = enabled
        updateLayout()
    }

    /// nil 表示填满容器。
    static func targetWidth(
        enabled: Bool, hasDivision: Bool, containerSize: CGSize, windowSize: CGSize
    ) -> CGFloat? {
        guard enabled, hasDivision,
              [containerSize.width, containerSize.height, windowSize.width, windowSize.height]
                .allSatisfy({ $0.isFinite && $0 > 0 }),
              windowSize.width > windowSize.height else { return nil }
        return min(containerSize.width, windowSize.width * 0.57)
    }

    /// 从当前容器及其所属窗口取值，不缓存显示区或尺寸。
    func updateLayout() {
        guard let container else { return }
        let window = container.window
        let width = Self.targetWidth(
            enabled: enabled,
            hasDivision: enabled && window.map { Self.hasDivision(in: $0) } == true,
            containerSize: container.bounds.size,
            windowSize: window?.bounds.size ?? .zero
        )
        if let width, width < container.bounds.width {
            if !limitedWidth.isActive {
                fullWidth.isActive = false
                limitedWidth.constant = width
                limitedWidth.isActive = true
            } else if limitedWidth.constant != width {
                limitedWidth.constant = width
            } else { return }
        } else {
            guard !fullWidth.isActive else { return }
            limitedWidth.isActive = false
            fullWidth.isActive = true
        }
        container.setNeedsLayout()
    }

    private static func hasDivision(in window: UIWindow) -> Bool {
        #if compiler(>=6.4)
        guard #available(iOS 27.1, *), window.traitCollection.userInterfaceIdiom == .phone,
              window.bounds.width > window.bounds.height else { return false }
        // 在真实窗口查，避免内嵌容器恰好不覆盖分隔区域；铺平时也查询 inactive 区域。
        return !window.reservedRegions(kind: .division, options: [.includeInactive]).isEmpty
        #else
        return false
        #endif
    }
}
