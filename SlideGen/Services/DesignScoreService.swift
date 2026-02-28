import Foundation
import SwiftUI

// MARK: - Design Score Service
// LLMを使ってスライドのデザイン品質を採点し、改善提案を生成

@MainActor
class DesignScoreService: ObservableObject {
    @Published var isAnalyzing = false
    @Published var result: DesignScoreResult?
    @Published var error: String?

    func analyze(presentation: Presentation, llmService: LLMService) async {
        isAnalyzing = true
        error = nil
        result = nil

        let scores = await llmService.scorePresentation(presentation)
        result = scores
        isAnalyzing = false
    }

    /// 現在のスライドのレイアウトを文字量に応じて最適化
    func optimizeLayout(for slide: Slide) -> SlideLayout {
        let totalText = slide.title + slide.bodyText + slide.bulletPoints.joined()
        let charCount = totalText.count

        if !slide.bulletPoints.isEmpty {
            return .titleAndBullets
        } else if slide.imageData != nil || slide.imageSystemName != nil {
            return .titleAndImage
        } else if charCount < 20 {
            return .titleOnly
        } else if charCount > 200 {
            return .titleAndBullets
        } else {
            return .titleAndBody
        }
    }
}

// MARK: - Score Result

struct DesignScoreResult {
    struct CategoryScore {
        let name: String
        let score: Int      // 0〜100
        let comment: String
        let icon: String
    }

    let overall: Int
    let categories: [CategoryScore]
    let suggestions: [String]
    let strongPoints: [String]
}

// MARK: - Design Score View

struct DesignScoreView: View {
    let presentation: Presentation
    @EnvironmentObject var llmService: LLMService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var service = DesignScoreService()

    var body: some View {
        NavigationStack {
            Group {
                if service.isAnalyzing {
                    analyzingView
                } else if let result = service.result {
                    resultView(result)
                } else {
                    startView
                }
            }
            .navigationTitle("AIデザインスコア")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private var startView: some View {
        VStack(spacing: 24) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text("デザイン診断")
                    .font(.title2).fontWeight(.bold)
                Text("AIがスライドの可読性・構成・バランスを\n採点して改善提案します")
                    .font(.body).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let error = service.error {
                Text(error).foregroundStyle(.red).font(.caption)
            }

            Button {
                Task { await service.analyze(presentation: presentation, llmService: llmService) }
            } label: {
                Label("分析開始", systemImage: "sparkles")
                    .font(.headline)
                    .padding(.horizontal, 32).padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .disabled(presentation.slides.isEmpty)
        }
        .padding()
    }

    private var analyzingView: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.5)
            Text("AIが分析中...")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func resultView(_ result: DesignScoreResult) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                // 総合スコア
                overallScoreCard(result.overall)

                // カテゴリ別
                ForEach(result.categories, id: \.name) { cat in
                    categoryCard(cat)
                }

                // 強み
                if !result.strongPoints.isEmpty {
                    bulletSection(
                        title: "強み",
                        icon: "hand.thumbsup.fill",
                        color: .green,
                        items: result.strongPoints
                    )
                }

                // 改善提案
                if !result.suggestions.isEmpty {
                    bulletSection(
                        title: "改善提案",
                        icon: "lightbulb.fill",
                        color: .orange,
                        items: result.suggestions
                    )
                }

                // 再分析ボタン
                Button {
                    Task { await service.analyze(presentation: presentation, llmService: llmService) }
                } label: {
                    Label("再分析", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .padding(.bottom)
            }
            .padding()
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func overallScoreCard(_ score: Int) -> some View {
        VStack(spacing: 8) {
            Text("総合スコア")
                .font(.subheadline).foregroundStyle(.secondary)
            Text("\(score)")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(scoreColor(score))
            Text(scoreLabel(score))
                .font(.headline)
                .foregroundStyle(scoreColor(score))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func categoryCard(_ cat: DesignScoreResult.CategoryScore) -> some View {
        HStack(spacing: 16) {
            Image(systemName: cat.icon)
                .font(.title2)
                .foregroundStyle(scoreColor(cat.score))
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(cat.name).font(.subheadline).fontWeight(.semibold)
                    Spacer()
                    Text("\(cat.score)").font(.subheadline).fontWeight(.bold)
                        .foregroundStyle(scoreColor(cat.score))
                }
                ProgressView(value: Double(cat.score), total: 100)
                    .tint(scoreColor(cat.score))
                Text(cat.comment).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func bulletSection(title: String, icon: String, color: Color, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon)
                .font(.headline)
                .foregroundStyle(color)

            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Circle().fill(color).frame(width: 6, height: 6).padding(.top, 6)
                    Text(item).font(.subheadline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func scoreColor(_ score: Int) -> Color {
        switch score {
        case 80...100: return .green
        case 60..<80:  return .blue
        case 40..<60:  return .orange
        default:       return .red
        }
    }

    private func scoreLabel(_ score: Int) -> String {
        switch score {
        case 90...100: return "素晴らしい"
        case 80..<90:  return "良い"
        case 70..<80:  return "まずまず"
        case 60..<70:  return "改善余地あり"
        default:       return "要改善"
        }
    }
}
