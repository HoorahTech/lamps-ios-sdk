import UIKit
import LampsSDK

@objc(LAMPSSDKViewController)
final class LAMPSSDKViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private static let demoGameId = "10001"

    private struct Item {
        let title: String
        let action: Selector
    }

    private struct Section {
        let title: String
        let items: [Item]
    }

    private let sections: [Section] = [
        Section(title: "功能", items: [
            Item(title: "打开游戏中心", action: #selector(openGameCenter)),
            Item(title: "打开单个游戏", action: #selector(openGame))
        ]),
        Section(title: "调试", items: [
            Item(title: "makeGameCenterView 测试", action: #selector(openGameCenterEmbed)),
            Item(title: "模拟 Custom Adapter", action: #selector(openMockCustomReward)),
            Item(title: "Bridge 测试", action: #selector(openBridgeTest)),
            Item(title: "调试工具", action: #selector(openDevTools))
        ])
    ]

    private lazy var tableView: UITableView = {
        let tableView = UITableView(frame: .zero, style: .insetGrouped)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 52
        tableView.backgroundColor = UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "item")
        return tableView
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Lamps Demo"
        if #available(iOS 13.0, *) {
            overrideUserInterfaceStyle = .light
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
        view.backgroundColor = UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        if #available(iOS 13.0, *) {
            return .darkContent
        }
        return .default
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].items.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "item", for: indexPath)
        let item = sections[indexPath.section].items[indexPath.row]
        cell.textLabel?.text = item.title
        cell.textLabel?.font = .systemFont(ofSize: 16)
        cell.textLabel?.textColor = .black
        cell.accessoryType = .disclosureIndicator
        cell.backgroundColor = .white
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        perform(sections[indexPath.section].items[indexPath.row].action)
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

    @objc private func openBridgeTest() {
        navigationController?.pushViewController(LAMPSSDKBridgeTestViewController(), animated: true)
    }

    @objc private func openDevTools() {
        LampsDevTools.push(from: self)
    }
}

/// Bridge 调试列表。单项测试页从这里进入。
final class LAMPSSDKBridgeTestViewController: UIViewController {
    private lazy var stackView: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [
            makeButton(title: "限宽测试", action: #selector(openWebWidthTest))
        ])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 16
        return stack
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Bridge 测试"
        view.backgroundColor = .white
        view.addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 80),
            stackView.widthAnchor.constraint(equalToConstant: 320)
        ])
    }

    private func makeButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16)
        button.backgroundColor = UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        button.layer.cornerRadius = 8
        button.addTarget(self, action: action, for: .touchUpInside)
        button.heightAnchor.constraint(equalToConstant: 56).isActive = true
        return button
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
              <button onclick="post('lamps.ui.pageclose', {})">返回</button>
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
