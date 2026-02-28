import Foundation
import SwiftUI

// MARK: - On-Device LLM Service
// iOS 26+ の Apple Foundation Models を使用
// 対応していないデバイスではフォールバックのテンプレートベース生成を使用

@MainActor
class LLMService: ObservableObject {
    @Published var isGenerating = false
    @Published var generationProgress: String = ""
    @Published var errorMessage: String?

    // Apple Foundation Models が利用可能かチェック
    var isFoundationModelsAvailable: Bool {
        if #available(iOS 26.0, *) {
            return true
        }
        return false
    }

    // MARK: - スライド生成

    func generateSlides(
        from prompt: String,
        template: SlideTemplate,
        slideCount: Int = 5
    ) async -> [Slide] {
        isGenerating = true
        generationProgress = "スライドを生成中..."
        errorMessage = nil
        defer {
            isGenerating = false
            generationProgress = ""
        }

        // iOS 26+ で Apple Foundation Models が使える場合
        if #available(iOS 26.0, *) {
            do {
                return try await generateWithFoundationModels(
                    prompt: prompt,
                    slideCount: slideCount
                )
            } catch {
                // フォールバック
                errorMessage = "AI生成に失敗しました。テンプレートベースで生成します。"
                return generateFallbackSlides(from: prompt, slideCount: slideCount)
            }
        }

        // フォールバック: テンプレートベース生成
        return generateFallbackSlides(from: prompt, slideCount: slideCount)
    }

    // MARK: - Apple Foundation Models を使った生成

    @available(iOS 26.0, *)
    private func generateWithFoundationModels(
        prompt: String,
        slideCount: Int
    ) async throws -> [Slide] {
        // Apple Foundation Models (FoundationModels framework) を使用
        // 実際のAPIは以下のように使用:
        //
        // import FoundationModels
        // let session = LanguageModelSession()
        // let response = try await session.respond(to: systemPrompt + userPrompt)
        //
        // ここではFrameworkの利用を想定した実装を記述

        generationProgress = "AIがスライド構成を考えています..."

        let systemPrompt = """
        あなたはプレゼンテーションのスライドを作成するアシスタントです。
        ユーザーのテーマに基づいて、\(slideCount)枚のスライドを作成してください。

        各スライドは以下のJSON形式で出力してください:
        [
          {
            "layout": "titleOnly|titleAndBody|titleAndBullets",
            "title": "スライドタイトル",
            "bodyText": "本文テキスト",
            "bulletPoints": ["項目1", "項目2"],
            "notes": "発表者ノート"
          }
        ]

        1枚目は必ずタイトルスライド(titleOnly)にしてください。
        最後のスライドはまとめにしてください。
        """

        // Foundation Models APIを呼び出し
        // 注: 実際のデバイスでは FoundationModels フレームワークを import して使用
        // シミュレータやFoundation Modelsが使えない場合はフォールバック
        return try await callFoundationModels(
            systemPrompt: systemPrompt,
            userPrompt: "テーマ: \(prompt)",
            slideCount: slideCount
        )
    }

    @available(iOS 26.0, *)
    private func callFoundationModels(
        systemPrompt: String,
        userPrompt: String,
        slideCount: Int
    ) async throws -> [Slide] {
        // FoundationModels フレームワークを使用した実装
        // 実機では以下のコードが動作します:
        //
        // import FoundationModels
        //
        // let session = LanguageModelSession(
        //     instructions: systemPrompt
        // )
        // let response = try await session.respond(to: userPrompt)
        // let jsonString = response.content
        // return parseSlides(from: jsonString)

        // 開発/シミュレータ用: テンプレートベース生成にフォールバック
        // 実機ビルド時はこのブロックを上記のFoundation Models呼び出しに置き換えてください
        return generateFallbackSlides(from: userPrompt, slideCount: slideCount)
    }

    // MARK: - JSON パース

    private func parseSlides(from jsonString: String) -> [Slide] {
        // JSONからスライドを抽出
        guard let jsonData = extractJSON(from: jsonString)?.data(using: .utf8) else {
            return []
        }

        struct SlideJSON: Codable {
            let layout: String?
            let title: String
            let bodyText: String?
            let bulletPoints: [String]?
            let notes: String?
        }

        do {
            let decoded = try JSONDecoder().decode([SlideJSON].self, from: jsonData)
            return decoded.map { json in
                let layout: SlideLayout = {
                    switch json.layout {
                    case "titleOnly": return .titleOnly
                    case "titleAndBody": return .titleAndBody
                    case "titleAndBullets": return .titleAndBullets
                    case "titleAndImage": return .titleAndImage
                    default: return .titleAndBody
                    }
                }()
                return Slide(
                    layout: layout,
                    title: json.title,
                    bodyText: json.bodyText ?? "",
                    bulletPoints: json.bulletPoints ?? [],
                    notes: json.notes ?? ""
                )
            }
        } catch {
            return []
        }
    }

    private func extractJSON(from text: String) -> String? {
        // JSON配列部分を抽出
        guard let startIndex = text.firstIndex(of: "["),
              let endIndex = text.lastIndex(of: "]") else {
            return nil
        }
        return String(text[startIndex...endIndex])
    }

    // MARK: - フォールバック生成 (テンプレートベース)

    // MARK: - テキストからスライド生成（WebImport/CameraImport用）

    func generateSlidesFromText(_ text: String) async -> [Slide] {
        isGenerating = true
        generationProgress = "テキストからスライドを生成中..."
        defer {
            isGenerating = false
            generationProgress = ""
        }

        // テキストを段落ごとに分割してスライド化
        let paragraphs = text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if paragraphs.isEmpty {
            return [Slide(layout: .titleOnly, title: "空のコンテンツ")]
        }

        var slides: [Slide] = []

        // 最初の段落をタイトルスライドに
        let firstPara = paragraphs[0]
        let titleLines = firstPara.components(separatedBy: "\n")
        slides.append(Slide(
            layout: .titleOnly,
            title: String(titleLines[0].prefix(50)),
            bodyText: titleLines.count > 1 ? titleLines.dropFirst().joined(separator: "\n") : ""
        ))

        // 残りの段落をコンテンツスライドに
        for (index, para) in paragraphs.dropFirst().enumerated() {
            let lines = para.components(separatedBy: "\n")
            let title = lines.first ?? "スライド \(index + 2)"

            // 箇条書きっぽい内容かどうかチェック
            let isBulletLike = lines.dropFirst().allSatisfy { line in
                line.hasPrefix("- ") || line.hasPrefix("• ") || line.hasPrefix("* ")
            }

            if isBulletLike && lines.count > 1 {
                let bullets = lines.dropFirst().map { line in
                    line.trimmingCharacters(in: .whitespaces)
                        .replacingOccurrences(of: "^[-•*]\\s*", with: "", options: .regularExpression)
                }
                slides.append(Slide(
                    layout: .titleAndBullets,
                    title: String(title.prefix(50)),
                    bulletPoints: bullets
                ))
            } else {
                slides.append(Slide(
                    layout: .titleAndBody,
                    title: String(title.prefix(50)),
                    bodyText: lines.dropFirst().joined(separator: "\n")
                ))
            }

            // 最大10スライドまで
            if slides.count >= 10 { break }
        }

        return slides
    }

    // MARK: - プレゼンテーション採点（DesignScoreService用）

    func scorePresentation(_ presentation: Presentation) async -> DesignScoreResult {
        generationProgress = "デザインを分析中..."

        // スライドの統計情報を計算
        let slides = presentation.slides
        let slideCount = slides.count

        // 各カテゴリのスコアを計算
        var readabilityScore = 80
        var structureScore = 80
        var balanceScore = 80
        var consistencyScore = 85

        var suggestions: [String] = []
        var strongPoints: [String] = []

        // 1. 可読性チェック
        let avgTitleLength = slides.isEmpty ? 0 : slides.map { $0.title.count }.reduce(0, +) / max(1, slideCount)
        let avgBodyLength = slides.isEmpty ? 0 : slides.map { $0.bodyText.count }.reduce(0, +) / max(1, slideCount)

        if avgTitleLength > 30 {
            readabilityScore -= 15
            suggestions.append("タイトルが長すぎます。20文字以内を推奨します。")
        } else if avgTitleLength > 0 && avgTitleLength <= 20 {
            strongPoints.append("タイトルの長さが適切です")
        }

        if avgBodyLength > 200 {
            readabilityScore -= 20
            suggestions.append("本文テキストが多すぎます。箇条書きの活用を検討してください。")
        }

        // 2. 構造チェック
        if slideCount < 3 {
            structureScore -= 20
            suggestions.append("スライド数が少なすぎます。内容を分割して3枚以上にすることを推奨します。")
        } else if slideCount > 15 {
            structureScore -= 10
            suggestions.append("スライド数が多いです。15枚以内にまとめることを検討してください。")
        } else {
            strongPoints.append("スライド枚数が適切です")
        }

        // タイトルスライドの存在チェック
        let hasTitleSlide = slides.first?.layout == .titleOnly
        if !hasTitleSlide && !slides.isEmpty {
            structureScore -= 10
            suggestions.append("最初のスライドをタイトルスライドにすることを推奨します。")
        } else if hasTitleSlide {
            strongPoints.append("タイトルスライドが設定されています")
        }

        // 3. バランスチェック
        let layoutCounts = Dictionary(grouping: slides, by: { $0.layout }).mapValues { $0.count }
        let layoutVariety = layoutCounts.keys.count

        if layoutVariety == 1 && slideCount > 3 {
            balanceScore -= 15
            suggestions.append("レイアウトが単調です。異なるレイアウトを混ぜて変化をつけましょう。")
        } else if layoutVariety >= 3 {
            strongPoints.append("レイアウトにバリエーションがあります")
        }

        // 箇条書きの項目数チェック
        let bulletsPerSlide = slides.compactMap { $0.bulletPoints.isEmpty ? nil : $0.bulletPoints.count }
        if let maxBullets = bulletsPerSlide.max(), maxBullets > 6 {
            balanceScore -= 10
            suggestions.append("箇条書きの項目が多すぎるスライドがあります。6項目以内を推奨します。")
        }

        // 4. 一貫性チェック
        // ノートの有無をチェック
        let slidesWithNotes = slides.filter { !$0.notes.isEmpty }.count
        let notesRatio = slideCount > 0 ? Double(slidesWithNotes) / Double(slideCount) : 0

        if notesRatio == 0 {
            consistencyScore -= 5
            suggestions.append("発表者ノートを追加すると、プレゼンがスムーズになります。")
        } else if notesRatio > 0.7 {
            strongPoints.append("発表者ノートが充実しています")
        }

        // 総合スコア
        let overall = (readabilityScore + structureScore + balanceScore + consistencyScore) / 4

        let categories: [DesignScoreResult.CategoryScore] = [
            .init(name: "可読性", score: readabilityScore, comment: "テキストの読みやすさ", icon: "textformat.size"),
            .init(name: "構造", score: structureScore, comment: "スライドの論理的な流れ", icon: "list.bullet.rectangle"),
            .init(name: "バランス", score: balanceScore, comment: "レイアウトと情報量の配分", icon: "square.grid.2x2"),
            .init(name: "一貫性", score: consistencyScore, comment: "スタイルの統一感", icon: "checkmark.seal")
        ]

        return DesignScoreResult(
            overall: overall,
            categories: categories,
            suggestions: suggestions,
            strongPoints: strongPoints
        )
    }

    // MARK: - 翻訳（LiveCaptionService用）

    func translate(text: String, to language: String) async -> String {
        // iOS 26+ では Foundation の Translation API を使用可能
        // ここではフォールバックとして簡易実装

        // 空文字の場合はそのまま返す
        guard !text.isEmpty else { return text }

        // 実際のデバイスでは以下のように Translation API を使用:
        // import Translation
        // let result = try await TranslationSession.shared.translate(text, to: Locale(identifier: language))
        // return result.translatedText

        // フォールバック: 言語コードを付けて返す（デモ用）
        // 実機では Translation API や Apple Foundation Models を使用
        return "[\(language)] \(text)"
    }

    // MARK: - フォールバック生成 (テンプレートベース)

    func generateFallbackSlides(from prompt: String, slideCount: Int) -> [Slide] {
        let topic = prompt
            .replacingOccurrences(of: "テーマ: ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        var slides: [Slide] = []

        // 1. タイトルスライド
        slides.append(Slide(
            layout: .titleOnly,
            title: topic,
            bodyText: "プレゼンテーション",
            notes: "ここでテーマを紹介します"
        ))

        // 2. 概要スライド
        slides.append(Slide(
            layout: .titleAndBullets,
            title: "概要",
            bulletPoints: [
                "\(topic)の背景",
                "現状の課題",
                "提案するアプローチ",
                "期待される効果"
            ],
            notes: "全体の流れを説明します"
        ))

        // 3. 中間スライド
        let middleCount = max(1, slideCount - 3)
        let middleTopics = [
            ("背景と課題", "なぜ\(topic)が重要なのか、現在の課題について説明します。"),
            ("アプローチ", "\(topic)に対する具体的なアプローチを提案します。"),
            ("詳細", "\(topic)の詳細な内容について深掘りします。"),
            ("実践例", "\(topic)の実践的な活用事例を紹介します。"),
            ("成果と効果", "\(topic)によって得られる成果と効果をまとめます。")
        ]

        for i in 0..<middleCount {
            let topicIndex = i % middleTopics.count
            let (title, body) = middleTopics[topicIndex]
            slides.append(Slide(
                layout: .titleAndBody,
                title: title,
                bodyText: body,
                bulletPoints: [],
                notes: "\(title)について詳しく説明します"
            ))
        }

        // 最終: まとめスライド
        slides.append(Slide(
            layout: .titleAndBullets,
            title: "まとめ",
            bulletPoints: [
                "\(topic)の重要性",
                "主要なポイントの振り返り",
                "次のステップ",
                "ご質問・ご意見"
            ],
            notes: "まとめと質疑応答"
        ))

        return slides
    }
}
