import Foundation

/// Markdownテキストをスライド配列に変換するパーサー
struct MarkdownParser {

    /// Markdownテキストをパースしてスライド配列を返す
    /// - `# ` → タイトルスライド（titleOnly）
    /// - `## ` → セクションスライド（titleAndBody / titleAndBullets）
    /// - `- ` / `* ` → 箇条書き項目（直前のスライドに追加）
    /// - その他テキスト → 本文（直前のスライドに追加）
    static func parse(_ markdown: String) -> [Slide] {
        let lines = markdown.components(separatedBy: .newlines)
        var slides: [Slide] = []
        var currentSlide: SlideBuilder?

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("# ") && !trimmed.hasPrefix("## ") {
                // H1: 新しいタイトルスライド
                if let built = currentSlide?.build() {
                    slides.append(built)
                }
                let title = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                currentSlide = SlideBuilder(title: title, layout: .titleOnly)

            } else if trimmed.hasPrefix("## ") {
                // H2: 新しいセクションスライド
                if let built = currentSlide?.build() {
                    slides.append(built)
                }
                let title = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                currentSlide = SlideBuilder(title: title, layout: .titleAndBody)

            } else if trimmed.hasPrefix("### ") {
                // H3: サブセクション（本文付きスライド）
                if let built = currentSlide?.build() {
                    slides.append(built)
                }
                let title = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                currentSlide = SlideBuilder(title: title, layout: .titleAndBody)

            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                // 箇条書き
                let item = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if currentSlide == nil {
                    currentSlide = SlideBuilder(title: "スライド", layout: .titleAndBullets)
                }
                currentSlide?.bulletPoints.append(item)
                currentSlide?.layout = .titleAndBullets

            } else if !trimmed.isEmpty {
                // 通常テキスト → 本文
                if currentSlide == nil {
                    currentSlide = SlideBuilder(title: "スライド", layout: .titleAndBody)
                }
                if currentSlide!.bodyText.isEmpty {
                    currentSlide?.bodyText = trimmed
                } else {
                    currentSlide?.bodyText += "\n" + trimmed
                }
            }
        }

        // 最後のスライドを追加
        if let built = currentSlide?.build() {
            slides.append(built)
        }

        return slides
    }
}

// MARK: - Slide Builder

private struct SlideBuilder {
    var title: String
    var layout: SlideLayout
    var bodyText: String = ""
    var bulletPoints: [String] = []

    func build() -> Slide {
        Slide(
            layout: layout,
            title: title,
            bodyText: bodyText,
            bulletPoints: bulletPoints
        )
    }
}
