import SwiftUI
import UIKit
import WebKit

/**
 Trình phát chính thức của YouTube (IFrame API) trong một khung web. Theo quy định của YouTube, video chỉ phát khi đang
 hiện trên màn hình: rời màn hình hay về màn hình chính thì video tạm dừng.
 */
struct YouTubePlayerView: UIViewRepresentable {
    enum Content: Equatable {
        /// Cả playlist trên YouTube.
        case playlist(String)
        /// Một video; đổi mã thì phát video đó.
        case video(String)
    }

    let content: Content?
    /// Báo mã video mỗi khi sang video mới.
    var onVideoId: (String) -> Void = { _ in }
    /// Đang phát hay không.
    var onPlayingChange: (Bool) -> Void = { _ in }
    /// Hết video.
    var onEnded: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsPictureInPictureMediaPlayback = false
        configuration.userContentController.add(WeakMessageHandler(context.coordinator), name: Coordinator.handlerName)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        context.coordinator.webView = webView
        context.coordinator.callbacks(self)
        context.coordinator.show(content)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.callbacks(self)
        context.coordinator.show(content)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
        webView.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.handlerName)
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        static let handlerName = "nghekinh"
        /// Nguồn của trang trình phát: YouTube yêu cầu trình phát nhúng có địa chỉ nhận diện nơi nhúng.
        static let origin = "https://vn.nghekinh.app"

        weak var webView: WKWebView?
        private var onVideoId: (String) -> Void = { _ in }
        private var onPlayingChange: (Bool) -> Void = { _ in }
        private var onEnded: () -> Void = {}
        private var shown: Content?
        private var ready = false
        private var lastVideoId: String?

        override init() {
            super.init()
            // Về màn hình chính thì tạm dừng video (YouTube không cho phát nền).
            NotificationCenter.default.addObserver(
                self, selector: #selector(appDidEnterBackground),
                name: UIApplication.didEnterBackgroundNotification, object: nil
            )
        }

        @objc private func appDidEnterBackground() {
            pause()
        }

        func callbacks(_ view: YouTubePlayerView) {
            onVideoId = view.onVideoId
            onPlayingChange = view.onPlayingChange
            onEnded = view.onEnded
        }

        func show(_ content: Content?) {
            guard content != shown else { return }
            if case .video(let id)? = content, case .video? = shown, ready {
                shown = content
                webView?.evaluateJavaScript("player.loadVideoById('\(sanitizedYouTubeId(id))');")
                return
            }
            shown = content
            ready = false
            lastVideoId = nil
            guard let content else {
                webView?.loadHTMLString("", baseURL: nil)
                return
            }
            webView?.loadHTMLString(Self.page(for: content), baseURL: URL(string: Self.origin))
        }

        func pause() {
            webView?.evaluateJavaScript("if (window.player && player.pauseVideo) { player.pauseVideo(); }")
        }

        func stop() {
            pause()
            webView?.stopLoading()
            webView?.loadHTMLString("", baseURL: nil)
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
            switch type {
            case "ready":
                ready = true
            case "state":
                guard let state = (body["value"] as? NSNumber)?.intValue else { return }
                // 1: đang phát, 0: hết video.
                onPlayingChange(state == 1)
                if state == 0 { onEnded() }
            case "video":
                guard let id = body["value"] as? String, !id.isEmpty, id != lastVideoId else { return }
                lastVideoId = id
                onVideoId(id)
            default:
                break
            }
        }

        /// Trang chứa trình phát: tự phát, không gợi ý video kênh khác, phát ngay trong khung (không bung toàn màn hình).
        private static func page(for content: Content) -> String {
            let source: String
            switch content {
            case .playlist(let id):
                source = "playerVars: { listType: 'playlist', list: '\(sanitizedYouTubeId(id))', " + commonVars + " },"
            case .video(let id):
                source = "videoId: '\(sanitizedYouTubeId(id))', playerVars: { " + commonVars + " },"
            }
            return """
            <!DOCTYPE html>
            <html><head>
            <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
            <style>
            html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #000; overflow: hidden; }
            #player { position: absolute; top: 0; left: 0; width: 100%; height: 100%; }
            </style>
            </head><body>
            <div id="player"></div>
            <script>
            function post(type, value) {
              try { window.webkit.messageHandlers.\(handlerName).postMessage({ type: type, value: value }); } catch (e) {}
            }
            var player;
            function onYouTubeIframeAPIReady() {
              player = new YT.Player('player', {
                width: '100%', height: '100%',
                \(source)
                events: {
                  onReady: function (event) { post('ready', ''); event.target.playVideo(); },
                  onStateChange: function (event) {
                    post('state', event.data);
                    if (event.data === 1 || event.data === -1) {
                      var data = player.getVideoData ? player.getVideoData() : null;
                      if (data && data.video_id) { post('video', data.video_id); }
                    }
                  },
                  onError: function (event) { post('error', event.data); }
                }
              });
            }
            var tag = document.createElement('script');
            tag.src = 'https://www.youtube.com/iframe_api';
            document.head.appendChild(tag);
            </script>
            </body></html>
            """
        }

        private static let commonVars =
            "autoplay: 1, controls: 1, playsinline: 1, rel: 0, iv_load_policy: 3, fs: 1, origin: '\(origin)'"
    }
}

/// Giữ yếu bộ nhận tin nhắn từ trang web: khung web giữ chặt bộ nhận, giữ yếu để không bị giữ mãi trong bộ nhớ.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
