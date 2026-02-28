import SwiftUI

/// AirPlay接続時のiPhone側 発表者ビュー
/// 外部ディスプレイにスライドを表示しつつ、iPhone側では発表者ノート・タイマー・スライド操作を表示
struct PresenterView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var displayManager = ExternalDisplayManager.shared
    @ObservedObject private var watchService = WatchConnectivityService.shared

    @State private var currentIndex = 0
    @State private var elapsedSeconds = 0
    @State private var timerActive = false
    @State private var timer: Timer?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 現在のスライドプレビュー（小さめ）
                currentSlidePreview

                // 次のスライドプレビュー
                nextSlidePreview

                Divider()

                // 発表者ノート
                notesSection

                Spacer()

                // ナビゲーション＋タイマー
                controlBar
            }
            .navigationTitle("発表者ビュー")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("終了") {
                        stopPresentation()
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    connectionStatus
                }
            }
        }
        .onAppear {
            startPresentation()
            setupWatchCallbacks()
        }
        .onDisappear {
            timer?.invalidate()
            watchService.sendPresentationEnded()
            watchService.onNextSlide = nil
            watchService.onPreviousSlide = nil
        }
    }

    // MARK: - Current Slide Preview

    private var currentSlidePreview: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("現在のスライド")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            if !presentation.slides.isEmpty && currentIndex < presentation.slides.count {
                SlidePreviewCard(
                    slide: presentation.slides[currentIndex],
                    presentation: presentation
                )
                .frame(height: 180)
                .padding(.horizontal)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.accentColor, lineWidth: 2)
                        .padding(.horizontal)
                )
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Next Slide Preview

    private var nextSlidePreview: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("次のスライド")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            if currentIndex + 1 < presentation.slides.count {
                SlidePreviewCard(
                    slide: presentation.slides[currentIndex + 1],
                    presentation: presentation
                )
                .frame(height: 100)
                .padding(.horizontal)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .opacity(0.7)
            } else {
                HStack {
                    Spacer()
                    Text("最後のスライドです")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(height: 60)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Notes Section

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("発表者ノート")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            ScrollView {
                if !presentation.slides.isEmpty && currentIndex < presentation.slides.count {
                    let notes = presentation.slides[currentIndex].notes
                    Text(notes.isEmpty ? "ノートはありません" : notes)
                        .font(.body)
                        .foregroundStyle(notes.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding()
        .frame(maxHeight: 150)
    }

    // MARK: - Control Bar

    private var controlBar: some View {
        VStack(spacing: 8) {
            // タイマー
            timerDisplay

            // ナビゲーション
            HStack(spacing: 24) {
                Button {
                    navigateToPrevious()
                } label: {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.system(size: 40))
                }
                .disabled(currentIndex <= 0)

                VStack(spacing: 2) {
                    Text("\(currentIndex + 1) / \(presentation.slides.count)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .monospacedDigit()

                    Text("スライド")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Button {
                    navigateToNext()
                } label: {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 40))
                }
                .disabled(currentIndex >= presentation.slides.count - 1)
            }
            .padding(.horizontal)
        }
        .padding()
        .glassEffect()
    }

    // MARK: - Timer

    private var timerDisplay: some View {
        HStack(spacing: 12) {
            Button {
                if timerActive {
                    pauseTimer()
                } else {
                    startTimer()
                }
            } label: {
                Image(systemName: timerActive ? "pause.circle" : "play.circle")
                    .font(.title3)
            }

            Text(formattedTime)
                .font(.system(.title3, design: .monospaced))
                .fontWeight(.medium)
                .monospacedDigit()

            Button {
                resetTimer()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.caption)
            }
            .tint(.secondary)
        }
    }

    // MARK: - Connection Status

    private var connectionStatus: some View {
        HStack(spacing: 4) {
            Image(systemName: displayManager.isExternalDisplayConnected
                  ? "airplayvideo.circle.fill"
                  : "airplayvideo.circle")
                .foregroundStyle(displayManager.isExternalDisplayConnected ? .green : .secondary)
        }
    }

    // MARK: - Actions

    private func startPresentation() {
        displayManager.startPresentation(presentation)
        displayManager.showSlide(presentation: presentation, at: 0)
        watchService.sendPresentationStarted(
            title: presentation.title,
            totalSlides: presentation.slides.count
        )
        sendSlideInfoToWatch()
    }

    private func stopPresentation() {
        displayManager.stopPresentation()
        timer?.invalidate()
    }

    private func navigateToNext() {
        guard currentIndex < presentation.slides.count - 1 else { return }
        currentIndex += 1
        displayManager.showSlide(presentation: presentation, at: currentIndex)
        sendSlideInfoToWatch()
    }

    private func navigateToPrevious() {
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        displayManager.showSlide(presentation: presentation, at: currentIndex)
        sendSlideInfoToWatch()
    }

    // MARK: - Timer Actions

    private var formattedTime: String {
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func startTimer() {
        timerActive = true
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            Task { @MainActor in
                elapsedSeconds += 1
            }
        }
    }

    private func pauseTimer() {
        timerActive = false
        timer?.invalidate()
    }

    private func resetTimer() {
        pauseTimer()
        elapsedSeconds = 0
    }

    // MARK: - Watch Connectivity

    private func setupWatchCallbacks() {
        watchService.onNextSlide = {
            navigateToNext()
        }
        watchService.onPreviousSlide = {
            navigateToPrevious()
        }
    }

    private func sendSlideInfoToWatch() {
        guard currentIndex >= 0 && currentIndex < presentation.slides.count else { return }
        watchService.sendSlideInfo(
            currentIndex: currentIndex,
            totalSlides: presentation.slides.count,
            slideTitle: presentation.slides[currentIndex].title
        )
    }
}
