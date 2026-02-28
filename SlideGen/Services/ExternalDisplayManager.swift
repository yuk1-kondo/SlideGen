import SwiftUI
import UIKit

// MARK: - External Display Manager

/// AirPlay / 外部ディスプレイ接続を監視し、スライドを外部画面に表示する
@MainActor
final class ExternalDisplayManager: ObservableObject {
    static let shared = ExternalDisplayManager()

    @Published var isExternalDisplayConnected = false
    @Published var externalWindow: UIWindow?

    private var presentation: Presentation?
    private var currentSlideIndex: Int = 0
    private var hostingController: UIHostingController<AnyView>?

    private init() {
        setupNotifications()
        checkExistingScenes()
    }

    // MARK: - Setup

    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sceneDidConnect(_:)),
            name: UIScene.willConnectNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(sceneDidDisconnect(_:)),
            name: UIScene.didDisconnectNotification,
            object: nil
        )
    }

    private func checkExistingScenes() {
        // アプリ起動時に既に外部ディスプレイが接続されているかチェック
        for session in UIApplication.shared.openSessions {
            if let windowScene = session.scene as? UIWindowScene,
               windowScene.session.role == .windowExternalDisplayNonInteractive {
                configureExternalWindow(for: windowScene)
                break
            }
        }
    }

    // MARK: - Scene Notifications

    @objc private func sceneDidConnect(_ notification: Notification) {
        guard let windowScene = notification.object as? UIWindowScene,
              windowScene.session.role == .windowExternalDisplayNonInteractive else { return }
        configureExternalWindow(for: windowScene)
    }

    @objc private func sceneDidDisconnect(_ notification: Notification) {
        guard let windowScene = notification.object as? UIWindowScene,
              windowScene.session.role == .windowExternalDisplayNonInteractive else { return }
        teardownExternalWindow()
    }

    // MARK: - Window Management

    private func configureExternalWindow(for windowScene: UIWindowScene) {
        let window = UIWindow(windowScene: windowScene)

        // 初期表示: 接続待ちビュー
        let waitingView = ExternalDisplayWaitingView()
        let controller = UIHostingController(rootView: AnyView(waitingView))
        window.rootViewController = controller
        window.isHidden = false

        self.externalWindow = window
        self.hostingController = controller
        self.isExternalDisplayConnected = true

        // プレゼンが既にセットされていればスライド表示を開始
        if let presentation = self.presentation {
            showSlide(presentation: presentation, at: currentSlideIndex)
        }
    }

    private func teardownExternalWindow() {
        externalWindow?.isHidden = true
        externalWindow = nil
        hostingController = nil
        isExternalDisplayConnected = false
    }

    // MARK: - Presentation Control

    /// プレゼンテーションを外部ディスプレイに表示開始
    func startPresentation(_ presentation: Presentation) {
        self.presentation = presentation
        self.currentSlideIndex = 0
        if isExternalDisplayConnected {
            showSlide(presentation: presentation, at: 0)
        }
    }

    /// 外部ディスプレイのプレゼン表示を終了
    func stopPresentation() {
        self.presentation = nil
        self.currentSlideIndex = 0

        if isExternalDisplayConnected {
            let waitingView = ExternalDisplayWaitingView()
            hostingController?.rootView = AnyView(waitingView)
        }
    }

    /// 指定インデックスのスライドを外部ディスプレイに表示
    func showSlide(presentation: Presentation, at index: Int) {
        guard index >= 0 && index < presentation.slides.count else { return }
        self.presentation = presentation
        self.currentSlideIndex = index

        guard isExternalDisplayConnected else { return }

        let slide = presentation.slides[index]
        let slideView = ExternalSlideView(
            slide: slide,
            presentation: presentation,
            slideNumber: index + 1,
            totalSlides: presentation.slides.count
        )
        hostingController?.rootView = AnyView(slideView)
    }

    /// 現在のスライドインデックス
    var currentIndex: Int {
        currentSlideIndex
    }
}

// MARK: - External Display Waiting View

/// 外部ディスプレイ接続時、プレゼン開始前の待機画面
struct ExternalDisplayWaitingView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "airplayvideo")
                    .font(.system(size: 60))
                    .foregroundStyle(.white.opacity(0.6))

                Text("SlideGen")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)

                Text("プレゼンテーションを開始してください")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }
}

// MARK: - External Slide View

/// 外部ディスプレイに表示するスライドビュー（フルスクリーン）
struct ExternalSlideView: View {
    let slide: Slide
    let presentation: Presentation
    let slideNumber: Int
    let totalSlides: Int

    var body: some View {
        ZStack {
            // 背景色
            presentation.effectiveBackgroundColor
                .ignoresSafeArea()

            VStack {
                Spacer()

                // スライド本体
                SlidePreviewCard(slide: slide, presentation: presentation)
                    .padding(40)

                Spacer()

                // スライド番号（小さく右下に表示）
                HStack {
                    Spacer()
                    Text("\(slideNumber) / \(totalSlides)")
                        .font(.caption)
                        .foregroundStyle(presentation.effectiveBodyColor.opacity(0.4))
                        .padding()
                }
            }
        }
    }
}
