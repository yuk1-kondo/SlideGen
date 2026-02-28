import SwiftUI

// MARK: - Build Animation View
// プレゼンモード中にスライド要素（タイトル・箇条書き・画像）を順次表示するビルドアニメーション

struct BuildAnimationView: View {
    let slide: Slide
    let presentation: Presentation
    let isActive: Bool          // ビルドアニメーション有効/無効

    @State private var visibleStep: Int = 0
    @State private var hasAnimated = false

    // ビルドステップ数 (タイトル1 + 各要素)
    private var totalSteps: Int {
        var count = 1 // タイトル
        if !slide.bodyText.isEmpty { count += 1 }
        count += slide.bulletPoints.count
        if slide.imageData != nil || slide.imageSystemName != nil { count += 1 }
        return count
    }

    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width
            let h = geometry.size.height

            ZStack {
                // 背景
                presentation.effectiveBackgroundColor.ignoresSafeArea()

                switch slide.layout {
                case .titleOnly:
                    titleOnlyLayout(w: w, h: h)
                case .titleAndBody:
                    titleAndBodyLayout(w: w, h: h)
                case .titleAndBullets:
                    titleAndBulletsLayout(w: w, h: h)
                case .titleAndImage:
                    titleAndImageLayout(w: w, h: h)
                case .blank:
                    EmptyView()
                }
            }
        }
        .onAppear {
            guard isActive && !hasAnimated else { return }
            hasAnimated = true
            animateSteps()
        }
        .onTapGesture {
            guard isActive else { return }
            advanceStep()
        }
    }

    // MARK: - Layouts

    private func titleOnlyLayout(w: CGFloat, h: CGFloat) -> some View {
        VStack {
            Spacer()
            buildText(slide.title, font: titleFont(w: w), color: presentation.effectiveTitleColor, step: 0)
                .multilineTextAlignment(.center)
                .padding(.horizontal, w * 0.08)
            Spacer()
        }
    }

    private func titleAndBodyLayout(w: CGFloat, h: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: h * 0.04) {
            buildText(slide.title, font: titleFont(w: w), color: presentation.effectiveTitleColor, step: 0)
            if !slide.bodyText.isEmpty {
                buildText(slide.bodyText, font: bodyFont(w: w), color: presentation.effectiveBodyColor, step: 1)
            }
        }
        .padding(w * 0.06)
    }

    private func titleAndBulletsLayout(w: CGFloat, h: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: h * 0.03) {
            buildText(slide.title, font: titleFont(w: w), color: presentation.effectiveTitleColor, step: 0)

            VStack(alignment: .leading, spacing: h * 0.02) {
                ForEach(Array(slide.bulletPoints.enumerated()), id: \.offset) { idx, bullet in
                    buildBullet(bullet, font: bodyFont(w: w),
                                color: presentation.effectiveBodyColor,
                                accent: presentation.effectiveAccentColor,
                                step: 1 + idx)
                }
            }
        }
        .padding(w * 0.06)
    }

    private func titleAndImageLayout(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: h * 0.04) {
            buildText(slide.title, font: titleFont(w: w), color: presentation.effectiveTitleColor, step: 0)

            if let data = slide.imageData, let uiImage = UIImage(data: data) {
                buildElement(step: 1) {
                    Image(uiImage: uiImage)
                        .resizable().scaledToFit()
                        .frame(maxHeight: h * 0.5)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            } else if let name = slide.imageSystemName {
                buildElement(step: 1) {
                    Image(systemName: name)
                        .font(.system(size: w * 0.2))
                        .foregroundStyle(presentation.effectiveAccentColor)
                }
            }
        }
        .padding(w * 0.06)
    }

    // MARK: - Build Elements

    @ViewBuilder
    private func buildText(_ text: String, font: Font, color: Color, step: Int) -> some View {
        let visible = !isActive || visibleStep > step
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 20)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: visibleStep)
    }

    @ViewBuilder
    private func buildBullet(_ text: String, font: Font, color: Color, accent: Color, step: Int) -> some View {
        let visible = !isActive || visibleStep > step
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(accent).frame(width: 6, height: 6).padding(.top, 6)
            Text(text).font(font).foregroundStyle(color)
        }
        .opacity(visible ? 1 : 0)
        .offset(x: visible ? 0 : -20)
        .animation(.spring(response: 0.4, dampingFraction: 0.8).delay(Double(step) * 0.05), value: visibleStep)
    }

    @ViewBuilder
    private func buildElement<V: View>(step: Int, @ViewBuilder content: () -> V) -> some View {
        let visible = !isActive || visibleStep > step
        content()
            .opacity(visible ? 1 : 0)
            .scaleEffect(visible ? 1 : 0.8)
            .animation(.spring(response: 0.5, dampingFraction: 0.75), value: visibleStep)
    }

    // MARK: - Animation Control

    private func animateSteps() {
        visibleStep = 0
        // タイトルはすぐ表示
        withAnimation { visibleStep = 1 }
    }

    func advanceStep() {
        if visibleStep < totalSteps {
            withAnimation { visibleStep += 1 }
        }
    }

    func showAll() {
        withAnimation { visibleStep = totalSteps }
    }

    var isComplete: Bool { visibleStep >= totalSteps }

    // MARK: - Font Helpers

    private func titleFont(w: CGFloat) -> Font {
        .system(size: max(16, w * 0.05), weight: .bold)
    }

    private func bodyFont(w: CGFloat) -> Font {
        .system(size: max(12, w * 0.032))
    }
}
