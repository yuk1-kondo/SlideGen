import Foundation
import SwiftUI

// MARK: - Web Import Service
// URLからHTMLを取得し、LLMでスライドに変換

@MainActor
class WebImportService: ObservableObject {
    @Published var isLoading = false
    @Published var error: String?

    func fetchAndConvert(urlString: String, llmService: LLMService) async -> [Slide]? {
        guard let url = URL(string: urlString) else {
            error = "無効なURLです"
            return nil
        }
        isLoading = true
        error = nil

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200..<300).contains(httpResponse.statusCode) else {
                error = "ページの取得に失敗しました"
                isLoading = false
                return nil
            }

            // HTMLをテキストに変換（簡易的なタグ除去）
            let rawText = String(data: data, encoding: .utf8) ?? ""
            let plainText = stripHTML(rawText)
            let truncated = String(plainText.prefix(3000))

            // LLMでスライド生成
            let slides = await llmService.generateSlidesFromText(truncated)
            isLoading = false
            return slides
        } catch {
            self.error = "取得エラー: \(error.localizedDescription)"
            isLoading = false
            return nil
        }
    }

    private func stripHTML(_ html: String) -> String {
        // scriptとstyleタグの内容を除去
        var text = html
        while let r = text.range(of: "<script[^>]*>[\\s\\S]*?</script>",
                                  options: [.regularExpression, .caseInsensitive]) {
            text.removeSubrange(r)
        }
        while let r = text.range(of: "<style[^>]*>[\\s\\S]*?</style>",
                                  options: [.regularExpression, .caseInsensitive]) {
            text.removeSubrange(r)
        }
        // HTMLタグを除去
        while let r = text.range(of: "<[^>]+>", options: .regularExpression) {
            text.replaceSubrange(r, with: " ")
        }
        // 空白を整理
        text = text.components(separatedBy: .whitespacesAndNewlines)
                   .filter { !$0.isEmpty }
                   .joined(separator: " ")
        return text
    }
}

// MARK: - Web Import View

struct WebImportView: View {
    @EnvironmentObject var store: PresentationStore
    @EnvironmentObject var llmService: LLMService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var webService = WebImportService()

    @State private var urlText = ""
    @State private var generatedSlides: [Slide] = []
    @State private var showConfirm = false
    @State private var titleText = "Webからのインポート"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://example.com", text: $urlText)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("URL")
                } footer: {
                    Text("WebページのURLを入力するとAIがスライドに変換します")
                }

                if !generatedSlides.isEmpty {
                    Section {
                        TextField("タイトル", text: $titleText)
                    } header: {
                        Text("プレゼンタイトル")
                    }

                    Section {
                        ForEach(generatedSlides) { slide in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(slide.title).font(.headline)
                                if !slide.bodyText.isEmpty {
                                    Text(slide.bodyText).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    } header: {
                        Text("生成されたスライド (\(generatedSlides.count)枚)")
                    }
                }

                if let error = webService.error {
                    Section {
                        Text(error).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Webインポート")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if generatedSlides.isEmpty {
                        Button("取得") {
                            Task { await fetchURL() }
                        }
                        .disabled(urlText.isEmpty || webService.isLoading)
                    } else {
                        Button("作成") {
                            createPresentation()
                        }
                    }
                }
            }
            .overlay {
                if webService.isLoading {
                    ZStack {
                        Color.black.opacity(0.3).ignoresSafeArea()
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("AIが変換中...")
                                .font(.subheadline)
                                .foregroundStyle(.white)
                        }
                        .padding(24)
                        .glassEffect(.regular, in: .rect(cornerRadius: 16))
                    }
                }
            }
        }
    }

    private func fetchURL() async {
        generatedSlides = await webService.fetchAndConvert(
            urlString: urlText, llmService: llmService
        ) ?? []
        if !generatedSlides.isEmpty {
            if let host = URL(string: urlText)?.host {
                titleText = host
            }
        }
    }

    private func createPresentation() {
        _ = store.createFromSlides(title: titleText, template: .modern, slides: generatedSlides)
        dismiss()
    }
}
