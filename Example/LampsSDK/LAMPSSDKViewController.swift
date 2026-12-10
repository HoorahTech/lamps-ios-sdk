import UIKit
import LampsSDK

@objc(LAMPSSDKViewController)
final class LAMPSSDKViewController: UIViewController {
    private static let demoGameId = "10001"

    private lazy var stackView: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [
            makeButton(title: "打开游戏中心", action: #selector(openGameCenter)),
            makeButton(title: "打开单个游戏", action: #selector(openGame)),
            makeButton(title: "makeGameCenterView 测试", action: #selector(openGameCenterEmbed)),
            makeButton(title: "模拟 Custom Adapter", action: #selector(openMockCustomReward)),
            makeButton(title: "调试工具", action: #selector(openDevTools))
        ])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 16
        stack.distribution = .fillEqually
        return stack
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Lamps Demo"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "限宽测试",
            style: .plain,
            target: self,
            action: #selector(openWebWidthTest)
        )
        if #available(iOS 13.0, *) {
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = .white
            appearance.titleTextAttributes = [.foregroundColor: UIColor.black]
            navigationItem.standardAppearance = appearance
            navigationItem.scrollEdgeAppearance = appearance
            navigationItem.compactAppearance = appearance
        } else {
            navigationController?.navigationBar.isTranslucent = false
            navigationController?.navigationBar.barTintColor = .white
            navigationController?.navigationBar.titleTextAttributes = [
                .foregroundColor: UIColor.black
            ]
        }
        view.backgroundColor = .white
        view.addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 80),
            stackView.widthAnchor.constraint(equalToConstant: 320),
            stackView.heightAnchor.constraint(equalToConstant: 480)
        ])
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        if #available(iOS 13.0, *) {
            return .darkContent
        }
        return .default
    }

    private func makeButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16)
        button.backgroundColor = UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        button.layer.cornerRadius = 8
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func openGameCenter() {
        Lamps.showGameCenter(from: self) { success, error in
            if !success {
                NSLog("[LampsSDK Demo] %@", error?.localizedDescription ?? "gameCenter unavailable")
            }
        }
    }

    @objc private func openGame() {
        Lamps.showGame(gameId: "2", from: self) { success, error in
            if !success {
                NSLog("[LampsSDK Demo] %@", error?.localizedDescription ?? "game unavailable")
            }
        }
    }

    @objc private func openGameCenterEmbed() {
        navigationController?.pushViewController(LAMPSSDKGameCenterEmbedViewController(), animated: true)
    }

    @objc private func openMockCustomReward() {
        navigationController?.pushViewController(LAMPSSDKMockCustomRewardDebugViewController(), animated: true)
    }

    @objc private func openDevTools() {
        LampsDevTools.push(from: self)
    }

    @objc private func openWebWidthTest() {
        let page = LampsWebViewController(htmlString: """
            <!doctype html>
            <html lang="zh-CN">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1">
              <style>
                html { background: #dbeafe; color: #172554; }
                body { margin: 0; padding: 16px; font: 16px -apple-system, sans-serif; }
                button { margin: 0 8px 8px 0; padding: 8px 12px; font: inherit; }
                pre { white-space: pre-wrap; overflow-wrap: anywhere; }
              </style>
            </head>
            <body>
              <h2>WebView 限宽 Bridge 测试</h2>
              <p>在外屏或内屏竖向点一次「开启限宽」，保持当前页面，切到内屏横向查看宽度。</p>
              <button onclick="setWidthLimit(true)">开启限宽</button>
              <button onclick="setWidthLimit(false)">关闭限宽</button>
              <button onclick="setWidthLimit(1)">测试非法参数</button>
              <button onclick="post('lamps.ui.pageclose', {})">返回 Demo</button>
              <p id="width"></p>
              <pre id="result">还没有回包</pre>
              <script>
                let sequence = 0;
                const result = document.getElementById('result');
                const width = document.getElementById('width');

                function post(method, data) {
                  const id = 'width_test_' + (++sequence);
                  result.textContent = '等待回包：' + id;
                  window.webkit.messageHandlers.chatMessage.postMessage({ method, data, id });
                }

                function setWidthLimit(enabled) {
                  post('lamps.ui.setWebViewWidthLimit', { enabled });
                }

                window.receiveNativeMessage = function (message) {
                  result.textContent = JSON.stringify(message, null, 2);
                };

                function showWidth() {
                  width.textContent = 'H5 viewport 宽度：' + window.innerWidth + ' CSS px';
                }

                window.addEventListener('resize', showWidth);
                showWidth();
              </script>
            </body>
            </html>
            """)
        page.modalPresentationStyle = .fullScreen
        present(page, animated: true)
    }
}
