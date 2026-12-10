import UIKit
import LampsSDK

/// Bridge 调试列表。单项测试页从这里进入。
final class LAMPSSDKBridgeTestViewController: UIViewController {
    private lazy var stackView: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [
            makeButton(title: "限宽测试", action: #selector(openWebWidthTest)),
            makeButton(title: "操作栏和刷新", action: #selector(openGameBridgeTest))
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

    @objc private func openGameBridgeTest() {
        let page = LampsGameWebViewController(
            urlString: "https://www.lampsgame.com/lamps/index.html#/play?gameId=2&inClient=Y&appid=10002&v=12"
        )
        page.addDebugScript(Self.gameBridgeTestScript)
        page.modalPresentationStyle = .fullScreen
        present(page, animated: true)
    }

    /// 盖在线上游戏页底部。按钮走和 H5 一样的 Bridge，刷新后脚本会重新挂上。
    private static let gameBridgeTestScript = """
    (function () {
      if (window.__lampsBridgeTestInstalled) return;
      window.__lampsBridgeTestInstalled = true;
      var impl = window.receiveNativeMessage;
      function deliver(message) {
        try { if (typeof impl === 'function') impl(message); } catch (e) {}
        var node = document.getElementById('lamps-bridge-result');
        if (!node || !message || String(message.id || '').indexOf('game_bridge_') !== 0) return;
        node.textContent = JSON.stringify(message.data, null, 2);
      }
      try {
        Object.defineProperty(window, 'receiveNativeMessage', {
          configurable: true,
          enumerable: true,
          get: function () { return deliver; },
          set: function (fn) { impl = fn; }
        });
      } catch (e) {
        window.receiveNativeMessage = deliver;
      }
      var sequence = 0;
      function post(method, data) {
        var id = 'game_bridge_' + (++sequence);
        var node = document.getElementById('lamps-bridge-result');
        if (node) node.textContent = '等待回包：' + id;
        window.webkit.messageHandlers.chatMessage.postMessage({ method: method, data: data, id: id });
      }
      function mount() {
        if (!document.body) return;
        var bar = document.getElementById('lamps-bridge-test');
        if (!bar) {
          bar = document.createElement('div');
          bar.id = 'lamps-bridge-test';
          bar.style.cssText = 'position:fixed;left:8px;right:8px;bottom:12px;z-index:2147483647;background:rgba(255,255,255,.96);color:#172554;padding:10px;border-radius:12px;font:13px -apple-system,sans-serif;box-shadow:0 4px 16px rgba(0,0,0,.2);';
          bar.innerHTML = '<div style="margin-bottom:6px;font-weight:600;">Bridge 测试</div>'
            + '<button type="button" data-act="show" style="margin:0 6px 6px 0;padding:6px 8px;">显示操作栏</button>'
            + '<button type="button" data-act="hide" style="margin:0 6px 6px 0;padding:6px 8px;">隐藏操作栏</button>'
            + '<button type="button" data-act="bad" style="margin:0 6px 6px 0;padding:6px 8px;">非法参数</button>'
            + '<button type="button" data-act="reload" style="margin:0 6px 6px 0;padding:6px 8px;">刷新当前页</button>'
            + '<button type="button" data-act="back" style="margin:0 6px 6px 0;padding:6px 8px;">返回</button>'
            + '<pre id="lamps-bridge-result" style="white-space:pre-wrap;margin:8px 0 0;">还没有回包</pre>';
          bar.addEventListener('click', function (event) {
            var act = event.target && event.target.getAttribute && event.target.getAttribute('data-act');
            if (!act) return;
            event.preventDefault();
            event.stopPropagation();
            if (act === 'show') post('lamps.game.actionBar', { visible: true });
            else if (act === 'hide') post('lamps.game.actionBar', { visible: false });
            else if (act === 'bad') post('lamps.game.actionBar', { visible: 0 });
            else if (act === 'reload') post('lamps.common.reload', {});
            else if (act === 'back') post('lamps.ui.pageclose', {});
          }, true);
        }
        document.body.appendChild(bar);
      }
      document.addEventListener('DOMContentLoaded', mount);
      window.addEventListener('load', mount);
      setTimeout(mount, 300);
      setTimeout(mount, 1200);
    })();
    """
}
