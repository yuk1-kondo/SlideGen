import SwiftUI

struct AIEditView: View {
    @EnvironmentObject var llmService: LLMService
    @State var slide: Slide
    @Environment(\.dismiss) private var dismiss
    let onSave: (Slide) -> Void

    @State private var instruction = ""
    @State private var isProcessing = false

    private let suggestions = [
        "もっと簡潔にして",
        "具体例を追加して",
        "箇条書きに変換して",
        "専門用語を減らして",
        "インパクトのある表現にして",
        "データや数字を入れて"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 現在のスライドプレビュー
                currentSlidePreview

                Divider()

                // AI指示入力
                instructionSection

                // 提案チップス
                suggestionChips

                Spacer()
            }
            .navigationTitle("AIで編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("適用") {
                        onSave(slide)
                        dismiss()
                    }
                    .tint(.accentColor)
                }
            }
            .overlay {
                if isProcessing {
                    processingOverlay
                }
            }
        }
    }

    // MARK: - Current Slide Preview

    private var currentSlidePreview: some View {
        VStack(spacing: 8) {
            Text("編集中のスライド")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                Text(slide.title)
                    .font(.headline)

                if !slide.bodyText.isEmpty {
                    Text(slide.bodyText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }

                if !slide.bulletPoints.isEmpty {
                    ForEach(slide.bulletPoints.prefix(4), id: \.self) { point in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(.secondary)
                                .frame(width: 4, height: 4)
                            Text(point)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding()
    }

    // MARK: - Instruction

    private var instructionSection: some View {
        HStack(spacing: 8) {
            TextField("AIへの指示を入力...", text: $instruction)
                .textFieldStyle(.roundedBorder)

            Button {
                Task { await processAIEdit() }
            } label: {
                Image(systemName: "sparkles")
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(10)
                    .background(Color.accentColor, in: Circle())
            }
            .disabled(instruction.isEmpty || isProcessing)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    // MARK: - Suggestion Chips (Capsule)

    private var suggestionChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        instruction = suggestion
                        Task { await processAIEdit() }
                    } label: {
                        Text(suggestion)
                            .font(.caption)
                            .fontWeight(.medium)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color(.systemGray5), in: Capsule())
                    }
                    .foregroundStyle(.primary)
                    .disabled(isProcessing)
                }
            }
            .padding(.horizontal)
        }
    }

    // MARK: - Processing Overlay

    private var processingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .scaleEffect(1.2)
                Text("AIが編集中...")
                    .font(.headline)
                    .fontWeight(.bold)
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }

    // MARK: - AI Processing

    private func processAIEdit() async {
        isProcessing = true
        defer {
            isProcessing = false
            instruction = ""
        }

        // フォールバック: ルールベースの編集
        applyRuleBasedEdit(instruction: instruction)
    }

    private func applyRuleBasedEdit(instruction: String) {
        if instruction.contains("簡潔") || instruction.contains("短く") {
            // タイトルを短くする
            if slide.title.count > 10 {
                slide.title = String(slide.title.prefix(10)) + "..."
            }
            // 本文を短くする
            if slide.bodyText.count > 50 {
                let sentences = slide.bodyText.components(separatedBy: "。")
                slide.bodyText = sentences.prefix(2).joined(separator: "。")
                if !slide.bodyText.hasSuffix("。") { slide.bodyText += "。" }
            }
            // 箇条書きを減らす
            if slide.bulletPoints.count > 4 {
                slide.bulletPoints = Array(slide.bulletPoints.prefix(4))
            }
        }

        if instruction.contains("箇条書き") || instruction.contains("リスト") {
            // 本文を箇条書きに変換
            if !slide.bodyText.isEmpty {
                let sentences = slide.bodyText
                    .components(separatedBy: CharacterSet(charactersIn: "。、\n"))
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }

                slide.bulletPoints = sentences
                slide.bodyText = ""
                slide.layout = .titleAndBullets
            }
        }

        if instruction.contains("具体例") || instruction.contains("例を") {
            slide.bulletPoints.append("例: 具体的な活用シーンを記入してください")
            if slide.layout != .titleAndBullets {
                slide.layout = .titleAndBullets
            }
        }

        if instruction.contains("インパクト") || instruction.contains("強調") {
            if !slide.title.hasSuffix("!") {
                slide.title += "!"
            }
        }

        if instruction.contains("数字") || instruction.contains("データ") {
            slide.bulletPoints.append("XX%の改善効果（数字を入力してください）")
            if slide.layout != .titleAndBullets {
                slide.layout = .titleAndBullets
            }
        }

        if instruction.contains("専門用語") || instruction.contains("やさしく") || instruction.contains("わかりやすく") {
            slide.notes += "\n[メモ] 専門用語を平易な言葉に置き換えてください"
        }
    }
}
