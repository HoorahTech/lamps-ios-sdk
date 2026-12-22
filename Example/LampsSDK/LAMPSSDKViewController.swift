import UIKit
import LampsSDK
#if canImport(LampsDevTools)
import LampsDevTools
#endif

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
            Item(title: "更新用户画像", action: #selector(openUserPortraits)),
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
        Lamps.showGame(gameId: "697", from: self) { success, error in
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

    @objc private func openUserPortraits() {
        navigationController?.pushViewController(LAMPSSDKUserPortraitsViewController(), animated: true)
    }

    @objc private func openDevTools() {
        LampsDevTools.push(from: self)
    }
}
