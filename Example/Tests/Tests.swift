import XCTest
import UIKit
@testable import LampsSDK

final class Tests: XCTestCase {
    func testWidthPolicyAndFallbacks() {
        let inner = CGSize(width: 951, height: 669)
        let container = CGSize(width: 900, height: 600)
        XCTAssertEqual(LampsWebWidthLayout.targetWidth(
            enabled: true, hasDivision: true, containerSize: container, windowSize: inner
        ) ?? 0, 542.07, accuracy: 0.001)
        XCTAssertEqual(LampsWebWidthLayout.targetWidth(
            enabled: true, hasDivision: true,
            containerSize: CGSize(width: 320, height: 600), windowSize: inner
        ), 320)
        for enabled in [false, true] {
            for hasDivision in [false, true] where !enabled || !hasDivision {
                XCTAssertNil(LampsWebWidthLayout.targetWidth(
                    enabled: enabled, hasDivision: hasDivision,
                    containerSize: container, windowSize: inner
                ))
            }
        }
        for size in [CGSize.zero, CGSize(width: 669, height: 951), CGSize(width: 669, height: 669)] {
            XCTAssertNil(LampsWebWidthLayout.targetWidth(
                enabled: true, hasDivision: true, containerSize: container, windowSize: size
            ))
        }
        XCTAssertNil(LampsWebWidthLayout.targetWidth(
            enabled: true, hasDivision: true, containerSize: .zero, windowSize: inner
        ))
    }

    @MainActor
    func testBridgeValidationStateIsolationAndReloadPersistence() throws {
        let web = LampsWebView()
        let container = LampsGameCenterView(webView: web)
        container.frame = CGRect(x: 0, y: 0, width: 700, height: 400)
        let layout = try XCTUnwrap(web.widthLayout)
        let handler = try XCTUnwrap(web.bridge.handlers.first {
            $0.supportedMethods.contains("lamps.ui.setWebViewWidthLimit")
        })
        XCTAssertFalse(layout.enabled)
        var successCount = 0
        var errorCount = 0
        func call(_ data: [AnyHashable: Any]) {
            handler.handle(method: "lamps.ui.setWebViewWidthLimit", data: data,
                           success: { _ in successCount += 1 }, error: { _ in errorCount += 1 })
        }
        call(["enabled": true])
        call(["enabled": true])
        XCTAssertTrue(layout.enabled)
        XCTAssertEqual(successCount, 2)
        for data: [AnyHashable: Any] in [[:], ["enabled": 1], ["enabled": 0],
                                       ["enabled": "true"], ["enabled": NSNull()]] {
            call(data)
            XCTAssertTrue(layout.enabled)
        }
        XCTAssertEqual(errorCount, 5)
        web.loadHTMLString("<html><body>reload</body></html>", baseURL: nil)
        XCTAssertTrue(layout.enabled)
        let otherWeb = LampsWebView()
        let other = LampsGameCenterView(webView: otherWeb)
        XCTAssertFalse(try XCTUnwrap(otherWeb.widthLayout).enabled)
        call(["enabled": false])
        XCTAssertFalse(layout.enabled)
        XCTAssertEqual(successCount, 3)
        withExtendedLifetime(other) {}
    }

    @MainActor
    func testDefaultAndUnknownEnvironmentFollowContainerResize() {
        let web = LampsWebView()
        let container = LampsGameCenterView(webView: web)
        // 仅有内屏尺寸不应触发限宽，必须由所属窗口提供 division。
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 951, height: 669))
        let page = UIViewController()
        window.rootViewController = page
        window.isHidden = false
        defer { window.isHidden = true }
        page.loadViewIfNeeded()
        let host: UIView = page.view
        host.addSubview(container)
        let widthConstraint = container.widthAnchor.constraint(equalToConstant: 390)
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            container.topAnchor.constraint(equalTo: host.topAnchor),
            container.heightAnchor.constraint(equalToConstant: 600),
            widthConstraint
        ])
        for enabled in [false, true] {
            web.widthLayout?.setEnabled(enabled)
            for width in [390.0, 951.0, 320.0, 390.0] {
                widthConstraint.constant = width
                host.setNeedsLayout()
                host.layoutIfNeeded()
                container.layoutIfNeeded()
                XCTAssertEqual(container.bounds.width, width, accuracy: 0.001)
                XCTAssertEqual(web.frame.width, width, accuracy: 0.001)
                XCTAssertEqual(web.frame.minX, 0, accuracy: 0.001)
            }
        }
    }
}
