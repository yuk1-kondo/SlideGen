import Foundation
import WatchConnectivity

/// iPhone ↔ Apple Watch 間の通信を管理するサービス
/// iOS側: プレゼン情報の送信、Watchからのコマンド受信
class WatchConnectivityService: NSObject, ObservableObject {
    static let shared = WatchConnectivityService()

    @Published var isWatchReachable = false

    // Watchからのコマンドを受け取るコールバック
    var onNextSlide: (() -> Void)?
    var onPreviousSlide: (() -> Void)?

    private override init() {
        super.init()
    }

    /// WCSessionを有効化する
    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: - iPhone → Watch

    /// 現在のスライド情報をWatchに送信する
    func sendSlideInfo(currentIndex: Int, totalSlides: Int, slideTitle: String) {
        guard WCSession.default.isReachable else { return }
        let message: [String: Any] = [
            "type": "slideInfo",
            "currentIndex": currentIndex,
            "totalSlides": totalSlides,
            "slideTitle": slideTitle
        ]
        WCSession.default.sendMessage(message, replyHandler: nil) { error in
            // 送信エラーは静かに無視（Watchが見つからない場合など）
            print("Watch send error: \(error.localizedDescription)")
        }
    }

    /// プレゼンテーション開始をWatchに通知
    func sendPresentationStarted(title: String, totalSlides: Int) {
        guard WCSession.default.isReachable else { return }
        let message: [String: Any] = [
            "type": "presentationStarted",
            "title": title,
            "totalSlides": totalSlides
        ]
        WCSession.default.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    /// プレゼンテーション終了をWatchに通知
    func sendPresentationEnded() {
        guard WCSession.default.isReachable else { return }
        let message: [String: Any] = [
            "type": "presentationEnded"
        ]
        WCSession.default.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    /// タイマー情報をWatchに送信
    func sendTimerInfo(elapsedSeconds: Int, isActive: Bool) {
        guard WCSession.default.isReachable else { return }
        let message: [String: Any] = [
            "type": "timerInfo",
            "elapsedSeconds": elapsedSeconds,
            "isActive": isActive
        ]
        WCSession.default.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }
}

// MARK: - WCSessionDelegate

extension WatchConnectivityService: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            self.isWatchReachable = session.isReachable
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // 再アクティベート
        WCSession.default.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isWatchReachable = session.isReachable
        }
    }

    /// Watchからのコマンドを受信
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let type = message["type"] as? String else { return }
        DispatchQueue.main.async {
            switch type {
            case "nextSlide":
                self.onNextSlide?()
            case "previousSlide":
                self.onPreviousSlide?()
            default:
                break
            }
        }
    }
}
