import SwiftUI
import WatchConnectivity

/// Apple Watchのリモコン画面
struct WatchRemoteView: View {
    @StateObject private var connectivity = WatchSessionManager()

    var body: some View {
        Group {
            if connectivity.isPresentationActive {
                remoteControlView
            } else {
                waitingView
            }
        }
        .onAppear {
            connectivity.activate()
        }
    }

    // MARK: - Waiting View

    private var waitingView: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)

            Text("SlideGen")
                .font(.headline)

            Text("iPhoneでプレゼンを\n開始してください")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Remote Control

    private var remoteControlView: some View {
        VStack(spacing: 8) {
            // タイトル
            Text(connectivity.presentationTitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            // スライド番号
            Text("\(connectivity.currentSlideIndex + 1)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)

            Text("/ \(connectivity.totalSlides)")
                .font(.caption)
                .foregroundStyle(.secondary)

            // スライドタイトル
            Text(connectivity.slideTitle)
                .font(.caption2)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 4)

            Spacer()

            // コントロールボタン
            HStack(spacing: 20) {
                Button {
                    connectivity.sendPreviousSlide()
                } label: {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.system(size: 36))
                }
                .disabled(connectivity.currentSlideIndex <= 0)
                .buttonStyle(.plain)
                .foregroundStyle(connectivity.currentSlideIndex > 0 ? .white : .gray)

                Button {
                    connectivity.sendNextSlide()
                } label: {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 36))
                }
                .disabled(connectivity.currentSlideIndex >= connectivity.totalSlides - 1)
                .buttonStyle(.plain)
                .foregroundStyle(connectivity.currentSlideIndex < connectivity.totalSlides - 1 ? .white : .gray)
            }

            // タイマー
            if connectivity.timerElapsedSeconds > 0 {
                Text(connectivity.formattedTime)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(connectivity.timerActive ? .green : .orange)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Watch Session Manager

class WatchSessionManager: NSObject, ObservableObject {
    @Published var isPresentationActive = false
    @Published var presentationTitle = ""
    @Published var currentSlideIndex = 0
    @Published var totalSlides = 0
    @Published var slideTitle = ""
    @Published var timerElapsedSeconds = 0
    @Published var timerActive = false

    var formattedTime: String {
        let minutes = timerElapsedSeconds / 60
        let seconds = timerElapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // MARK: - Watch → iPhone

    func sendNextSlide() {
        guard WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["type": "nextSlide"], replyHandler: nil, errorHandler: nil)
    }

    func sendPreviousSlide() {
        guard WCSession.default.isReachable else { return }
        WCSession.default.sendMessage(["type": "previousSlide"], replyHandler: nil, errorHandler: nil)
    }
}

// MARK: - WCSessionDelegate

extension WatchSessionManager: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        // アクティベーション完了
    }

    /// iPhoneからのメッセージ受信
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let type = message["type"] as? String else { return }
        DispatchQueue.main.async {
            switch type {
            case "presentationStarted":
                self.isPresentationActive = true
                self.presentationTitle = message["title"] as? String ?? ""
                self.totalSlides = message["totalSlides"] as? Int ?? 0
                self.currentSlideIndex = 0

            case "presentationEnded":
                self.isPresentationActive = false

            case "slideInfo":
                self.currentSlideIndex = message["currentIndex"] as? Int ?? 0
                self.totalSlides = message["totalSlides"] as? Int ?? 0
                self.slideTitle = message["slideTitle"] as? String ?? ""

            case "timerInfo":
                self.timerElapsedSeconds = message["elapsedSeconds"] as? Int ?? 0
                self.timerActive = message["isActive"] as? Bool ?? false

            default:
                break
            }
        }
    }
}
