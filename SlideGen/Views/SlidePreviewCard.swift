import SwiftUI

struct SlidePreviewCard: View {
    let slide: Slide
    let template: SlideTemplate
    var backgroundColor: Color?
    var titleColor: Color?
    var bodyColor: Color?
    var accentColor: Color?

    private var bgColor: Color { backgroundColor ?? template.backgroundColor }
    private var ttlColor: Color { titleColor ?? template.titleColor }
    private var bdColor: Color { bodyColor ?? template.bodyColor }
    private var accColor: Color { accentColor ?? template.accentColor }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // 背景
                RoundedRectangle(cornerRadius: 12)
                    .fill(bgColor)

                // コンテンツ
                slideContent(in: geometry.size)

                // 描画データオーバーレイ
                if let drawingData = slide.drawingData {
                    DrawingThumbnailView(drawingData: drawingData, size: geometry.size)
                }
            }
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
        }
        .aspectRatio(16 / 9, contentMode: .fit)
    }

    @ViewBuilder
    private func slideContent(in size: CGSize) -> some View {
        let scaleFactor = size.width / 400

        switch slide.layout {
        case .titleOnly:
            titleOnlyLayout(scaleFactor: scaleFactor)
        case .titleAndBody:
            titleAndBodyLayout(scaleFactor: scaleFactor)
        case .titleAndBullets:
            titleAndBulletsLayout(scaleFactor: scaleFactor)
        case .titleAndImage:
            titleAndImageLayout(scaleFactor: scaleFactor)
        case .blank:
            Color.clear
        }
    }

    // MARK: - Layouts

    private func titleOnlyLayout(scaleFactor: CGFloat) -> some View {
        VStack(spacing: 8 * scaleFactor) {
            // アクセントライン
            RoundedRectangle(cornerRadius: 2)
                .fill(accColor)
                .frame(width: 60 * scaleFactor, height: 4 * scaleFactor)

            Text(slide.title)
                .font(.system(size: 24 * scaleFactor, weight: .bold))
                .foregroundStyle(ttlColor)
                .multilineTextAlignment(.center)

            if !slide.bodyText.isEmpty {
                Text(slide.bodyText)
                    .font(.system(size: 14 * scaleFactor))
                    .foregroundStyle(bdColor)
            }
        }
        .padding(24 * scaleFactor)
    }

    private func titleAndBodyLayout(scaleFactor: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12 * scaleFactor) {
            HStack(spacing: 8 * scaleFactor) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(accColor)
                    .frame(width: 4 * scaleFactor, height: 24 * scaleFactor)

                Text(slide.title)
                    .font(.system(size: 20 * scaleFactor, weight: .bold))
                    .foregroundStyle(ttlColor)
            }

            Divider()

            Text(slide.bodyText)
                .font(.system(size: 12 * scaleFactor))
                .foregroundStyle(bdColor)
                .lineSpacing(4 * scaleFactor)

            Spacer()
        }
        .padding(24 * scaleFactor)
    }

    private func titleAndBulletsLayout(scaleFactor: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 12 * scaleFactor) {
            HStack(spacing: 8 * scaleFactor) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(accColor)
                    .frame(width: 4 * scaleFactor, height: 24 * scaleFactor)

                Text(slide.title)
                    .font(.system(size: 20 * scaleFactor, weight: .bold))
                    .foregroundStyle(ttlColor)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8 * scaleFactor) {
                ForEach(slide.bulletPoints, id: \.self) { point in
                    HStack(alignment: .top, spacing: 8 * scaleFactor) {
                        Circle()
                            .fill(accColor)
                            .frame(width: 6 * scaleFactor, height: 6 * scaleFactor)
                            .offset(y: 5 * scaleFactor)

                        Text(point)
                            .font(.system(size: 12 * scaleFactor))
                            .foregroundStyle(bdColor)
                    }
                }
            }

            Spacer()
        }
        .padding(24 * scaleFactor)
    }

    private func titleAndImageLayout(scaleFactor: CGFloat) -> some View {
        HStack(spacing: 16 * scaleFactor) {
            VStack(alignment: .leading, spacing: 8 * scaleFactor) {
                Text(slide.title)
                    .font(.system(size: 18 * scaleFactor, weight: .bold))
                    .foregroundStyle(ttlColor)

                Text(slide.bodyText)
                    .font(.system(size: 11 * scaleFactor))
                    .foregroundStyle(bdColor)

                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 画像表示
            Group {
                if let imageData = slide.imageData,
                   let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 8 * scaleFactor))
                } else {
                    RoundedRectangle(cornerRadius: 8 * scaleFactor)
                        .fill(bdColor.opacity(0.1))
                        .overlay(
                            Image(systemName: slide.imageSystemName ?? "photo")
                                .font(.system(size: 24 * scaleFactor))
                                .foregroundStyle(bdColor.opacity(0.3))
                        )
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(24 * scaleFactor)
    }
}

// MARK: - Convenience initializer with Presentation

extension SlidePreviewCard {
    /// Presentationからカスタムカラーを自動適用するイニシャライザ
    init(slide: Slide, presentation: Presentation) {
        self.slide = slide
        self.template = presentation.template
        self.backgroundColor = presentation.customColors.backgroundColor?.color
        self.titleColor = presentation.customColors.titleColor?.color
        self.bodyColor = presentation.customColors.bodyColor?.color
        self.accentColor = presentation.customColors.accentColor?.color
    }
}
