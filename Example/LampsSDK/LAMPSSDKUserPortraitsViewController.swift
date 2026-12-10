import UIKit
import LampsSDK

/// 输入用户画像并调用 `Lamps.refreshUserPortraits`。只更新内存，不立刻重拉配置。
final class LAMPSSDKUserPortraitsViewController: UIViewController, UITextFieldDelegate {
    private let textField: UITextField = {
        let field = UITextField()
        field.translatesAutoresizingMaskIntoConstraints = false
        field.placeholder = "多个画像用英文逗号分隔"
        field.font = .systemFont(ofSize: 16)
        field.textColor = .black
        field.backgroundColor = .white
        field.layer.cornerRadius = 10
        field.clearButtonMode = .whileEditing
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.returnKeyType = .done
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 1))
        field.leftViewMode = .always
        return field
    }()

    private let statusLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 14)
        label.textColor = .black
        label.numberOfLines = 0
        return label
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "更新用户画像"
        if #available(iOS 13.0, *) {
            overrideUserInterfaceStyle = .light
        }
        view.backgroundColor = UIColor(red: 0.95, green: 0.95, blue: 0.96, alpha: 1)
        textField.delegate = self
        textField.text = Lamps.config?.userPortraits.joined(separator: ",")
        textField.addTarget(self, action: #selector(updatePortraits), for: .editingDidEndOnExit)

        let hint = UILabel()
        hint.translatesAutoresizingMaskIntoConstraints = false
        hint.font = .systemFont(ofSize: 13)
        hint.textColor = UIColor(white: 0.4, alpha: 1)
        hint.numberOfLines = 0
        hint.text = "只更新内存，不立刻重拉配置。之后发出的 Config 请求会带上这里的值。留空表示清空。"

        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle("更新", for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = UIColor(red: 0.09, green: 0.45, blue: 0.93, alpha: 1)
        button.layer.cornerRadius = 10
        button.addTarget(self, action: #selector(updatePortraits), for: .touchUpInside)

        view.addSubview(hint)
        view.addSubview(textField)
        view.addSubview(button)
        view.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            hint.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            hint.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            hint.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            textField.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 16),
            textField.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            textField.trailingAnchor.constraint(equalTo: hint.trailingAnchor),
            textField.heightAnchor.constraint(equalToConstant: 48),

            button.topAnchor.constraint(equalTo: textField.bottomAnchor, constant: 16),
            button.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: hint.trailingAnchor),
            button.heightAnchor.constraint(equalToConstant: 48),

            statusLabel.topAnchor.constraint(equalTo: button.bottomAnchor, constant: 16),
            statusLabel.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: hint.trailingAnchor)
        ])
        reloadStatus()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    @objc private func updatePortraits() {
        view.endEditing(true)
        let portraits = (textField.text ?? "")
            .split { $0 == "," || $0 == "，" || $0.isNewline }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        Lamps.refreshUserPortraits(portraits)
        textField.text = portraits.joined(separator: ",")
        reloadStatus()
    }

    private func reloadStatus() {
        let portraits = Lamps.config?.userPortraits ?? []
        statusLabel.text = portraits.isEmpty
            ? "当前画像：空"
            : "当前画像：\(portraits.joined(separator: ", "))"
    }
}
