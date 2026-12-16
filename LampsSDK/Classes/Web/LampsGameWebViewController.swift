import UIKit

/// 游戏 H5 容器：在 `LampsWebViewController` 之上增加悬浮菜单条（更多 + 关闭）。
/// 菜单可拖拽吸边，静止 3s 收成贴边半圆弧。首次进入在菜单下提示可拖动，安装周期内只出现一次。
/// 悬浮菜单默认隐藏。H5 用 `lamps.game.actionBar` 显示或隐藏。Bridge、加载、导航栏隐藏与 `closePage()` 行为与父类一致。
@objcMembers
public final class LampsGameWebViewController: LampsWebViewController {
    private lazy var menuBar: LampsGameMenuBar = {
        let bar = LampsGameMenuBar()
        bar.onClose = { [weak self] in
            self?.closePage()
        }
        bar.onRestart = { [weak self] in
            self?.reloadPage()
        }
        return bar
    }()

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(menuBar)
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Lamps.refreshConfigIfNeededOnGameEnter()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        menuBar.relayoutForSuperviewBoundsChange()
    }

    /// 显示或隐藏悬浮操作栏。仅游戏页使用。
    func setActionBarVisible(_ visible: Bool) {
        menuBar.setActionBarVisible(visible)
    }
}
