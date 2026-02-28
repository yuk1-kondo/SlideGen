import SwiftUI

struct PresentationModeView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @State private var currentIndex = 0
    @State private var showNotes = false
    @State private var showTimer = false
    @State private var elapsedSeconds = 0
    @State private var timerActive = false
    @State private var timer: Timer?
    @State private var dragOffset: CGFloat = 0
    @State private var isTransitioning = false
    @State private var showDrawing = false
    @State private var drawingMode: DrawingOverlayView.DrawingMode = .laser
    @ObservedObject private var watchService = WatchConnectivityService.shared
    // フェーズ3
    @State private var showLiveCaption = false
    @State private var enableBuildAnimation = false

    var body: some View {
        ZStack {
            // スライド表示
            Color.black.ignoresSafeArea()

            if !presentation.slides.isEmpty {
                slideContentView
            }

            // 描画オーバーレイ
            if showDrawing {
                DrawingOverlayView(
                    isActive: $showDrawing,
                    mode: $drawingMode
                )
            }

            // コントロールオーバーレイ
            VStack {
                // 上部バー
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body)
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                            .padding(10)
                            .glassEffect(.clear, in: .circle)
                    }

                    Spacer()

                    if showTimer {
                        timerDisplay
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        Button {
                            showLiveCaption = true
                        } label: {
                            Image(systemName: "captions.bubble")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.9))
                        }

                        Button {
                            enableBuildAnimation.toggle()
                        } label: {
                            Image(systemName: enableBuildAnimation ? "sparkles.rectangle.stack.fill" : "sparkles.rectangle.stack")
                                .font(.title3)
                                .foregroundStyle(enableBuildAnimation ? .yellow : .white.opacity(0.9))
                        }

                        Button {
                            showDrawing.toggle()
                        } label: {
                            Image(systemName: showDrawing ? "laser.burst" : "pencil.tip.crop.circle")
                                .font(.title3)
                                .foregroundStyle(showDrawing ? .red : .white.opacity(0.9))
                        }

                        Button {
                            showTimer.toggle()
                            if showTimer && !timerActive {
                                startTimer()
                            }
                        } label: {
                            Image(systemName: showTimer ? "timer.circle.fill" : "timer")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.9))
                        }

                        Button {
                            withAnimation { showNotes.toggle() }
                        } label: {
                            Image(systemName: showNotes ? "note.text.badge.plus" : "note.text")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glassEffect(.clear, in: .capsule)
                }
                .padding()

                Spacer()

                // 発表者ノート
                if showNotes && !presentation.slides.isEmpty {
                    notesPanel
                }

                // 下部ナビゲーション
                bottomBar
            }
        }
        .statusBarHidden()
        .onAppear {
            setupWatchCallbacks()
            watchService.sendPresentationStarted(
                title: presentation.title,
                totalSlides: presentation.slides.count
            )
            sendSlideInfoToWatch()
        }
        .onDisappear {
            timer?.invalidate()
            watchService.sendPresentationEnded()
            watchService.onNextSlide = nil
            watchService.onPreviousSlide = nil
        }
        .sheet(isPresented: $showLiveCaption) {
            LiveCaptionView(presentation: presentation)
        }
    }

    // MARK: - Slide Content with Transitions

    private var slideContentView: some View {
        GeometryReader { geometry in
            ZStack {
                slideView(for: currentIndex)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .offset(x: slideOffset(for: geometry.size.width))
                    .opacity(slideOpacity())
                    .scaleEffect(slideScale())
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if !isTransitioning {
                            dragOffset = value.translation.width
                        }
                    }
                    .onEnded { value in
                        handleDragEnd(value: value, screenWidth: geometry.size.width)
                    }
            )
        }
    }

    @ViewBuilder
    private func slideView(for index: Int) -> some View {
        if index >= 0 && index < presentation.slides.count {
            if enableBuildAnimation {
                BuildAnimationView(
                    slide: presentation.slides[index],
                    presentation: presentation,
                    isActive: true
                )
                .padding(20)
            } else {
                SlidePreviewCard(slide: presentation.slides[index], presentation: presentation)
                    .padding(20)
            }
        }
    }

    // MARK: - Transition Calculations

    private func slideOffset(for screenWidth: CGFloat) -> CGFloat {
        switch presentation.transition {
        case .slide, .push:
            return dragOffset
        case .none, .fade, .zoom:
            return 0
        }
    }

    private func slideOpacity() -> Double {
        switch presentation.transition {
        case .fade:
            let progress = abs(dragOffset) / 300.0
            return max(0.3, 1.0 - progress)
        case .none, .slide, .push, .zoom:
            return 1.0
        }
    }

    private func slideScale() -> CGFloat {
        switch presentation.transition {
        case .zoom:
            let progress = abs(dragOffset) / 300.0
            return max(0.8, 1.0 - progress * 0.2)
        case .none, .slide, .push, .fade:
            return 1.0
        }
    }

    // MARK: - Drag Handling

    private func handleDragEnd(value: DragGesture.Value, screenWidth: CGFloat) {
        let threshold: CGFloat = screenWidth * 0.2
        let velocity = value.predictedEndTranslation.width - value.translation.width

        if (value.translation.width < -threshold || velocity < -200) && currentIndex < presentation.slides.count - 1 {
            navigateToSlide(currentIndex + 1)
        } else if (value.translation.width > threshold || velocity > 200) && currentIndex > 0 {
            navigateToSlide(currentIndex - 1)
        } else {
            // スナップバック
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                dragOffset = 0
            }
        }
    }

    private func navigateToSlide(_ newIndex: Int) {
        isTransitioning = true
        let transitionAnimation = transitionAnimationForType()

        withAnimation(transitionAnimation) {
            dragOffset = 0
            currentIndex = newIndex
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            isTransitioning = false
        }

        // Watchにスライド情報を送信
        sendSlideInfoToWatch(index: newIndex)
    }

    private func transitionAnimationForType() -> Animation {
        switch presentation.transition {
        case .none:
            return .linear(duration: 0.01)
        case .slide:
            return .spring(response: 0.35, dampingFraction: 0.85)
        case .fade:
            return .easeInOut(duration: 0.3)
        case .push:
            return .easeOut(duration: 0.3)
        case .zoom:
            return .spring(response: 0.4, dampingFraction: 0.8)
        }
    }

    // MARK: - Timer (Liquid Glass Capsule)

    private var timerDisplay: some View {
        HStack(spacing: 6) {
            Image(systemName: timerActive ? "pause.fill" : "play.fill")
                .font(.caption)
            Text(formattedTime)
                .font(.system(.body, design: .monospaced))
                .fontWeight(.medium)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .glassEffect(.clear, in: .capsule)
        .onTapGesture {
            if timerActive {
                pauseTimer()
            } else {
                startTimer()
            }
        }
        .onLongPressGesture {
            resetTimer()
        }
    }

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

    // MARK: - Notes Panel (Liquid Glass)

    private var notesPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("発表者ノート")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
            }

            Text(presentation.slides[currentIndex].notes.isEmpty
                 ? "ノートはありません"
                 : presentation.slides[currentIndex].notes)
                .font(.subheadline)
                .foregroundStyle(presentation.slides[currentIndex].notes.isEmpty
                                 ? .white.opacity(0.4) : .white.opacity(0.9))
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.clear, in: .rect(cornerRadius: 16))
        .padding(.horizontal)
    }

    // MARK: - Bottom Bar (Liquid Glass)

    private var bottomBar: some View {
        HStack {
            Button {
                if currentIndex > 0 {
                    navigateToSlide(currentIndex - 1)
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(currentIndex > 0 ? 0.9 : 0.3))
            }
            .disabled(currentIndex == 0)

            Spacer()

            Text("\(currentIndex + 1) / \(presentation.slides.count)")
                .font(.subheadline)
                .fontWeight(.medium)
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.9))

            Spacer()

            Button {
                if currentIndex < presentation.slides.count - 1 {
                    navigateToSlide(currentIndex + 1)
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(currentIndex < presentation.slides.count - 1 ? 0.9 : 0.3))
            }
            .disabled(currentIndex >= presentation.slides.count - 1)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .glassEffect(.clear, in: .capsule)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    // MARK: - Watch Connectivity

    private func setupWatchCallbacks() {
        watchService.onNextSlide = {
            if currentIndex < presentation.slides.count - 1 {
                navigateToSlide(currentIndex + 1)
            }
        }
        watchService.onPreviousSlide = {
            if currentIndex > 0 {
                navigateToSlide(currentIndex - 1)
            }
        }
    }

    private func sendSlideInfoToWatch(index: Int? = nil) {
        let idx = index ?? currentIndex
        guard idx >= 0 && idx < presentation.slides.count else { return }
        watchService.sendSlideInfo(
            currentIndex: idx,
            totalSlides: presentation.slides.count,
            slideTitle: presentation.slides[idx].title
        )
    }
}
