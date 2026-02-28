import SwiftUI
import UniformTypeIdentifiers

/// Markdownテキストをインポートしてプレゼンテーションを作成するビュー
struct MarkdownImportView: View {
    @EnvironmentObject var store: PresentationStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var markdownText = ""
    @State private var selectedTemplate: SlideTemplate = .modern
    @State private var showTemplateSelector = false
    @State private var showFileImporter = false
    @State private var parsedSlideCount = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("プレゼンテーションのタイトル", text: $title)
                        .font(.headline)
                } header: {
                    Text("タイトル")
                        .fontWeight(.bold)
                }

                Section {
                    TextEditor(text: $markdownText)
                        .frame(minHeight: 200)
                        .font(.system(.body, design: .monospaced))
                        .overlay(alignment: .topLeading) {
                            if markdownText.isEmpty {
                                Text("# タイトルスライド\n\n## セクション1\n\n- ポイント1\n- ポイント2\n\n## セクション2\n\n本文テキスト...")
                                    .foregroundStyle(.tertiary)
                                    .font(.system(.body, design: .monospaced))
                                    .padding(.top, 8)
                                    .allowsHitTesting(false)
                            }
                        }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("ファイルから読み込み", systemImage: "doc.text")
                    }
                } header: {
                    Text("Markdownテキスト")
                        .fontWeight(.bold)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("対応する記法:")
                        Text("  # → タイトルスライド")
                        Text("  ## → セクションスライド")
                        Text("  - / * → 箇条書き")
                        Text("  その他 → 本文テキスト")
                    }
                    .font(.caption)
                }

                // テンプレート選択
                Section {
                    Button {
                        showTemplateSelector = true
                    } label: {
                        HStack {
                            TemplatePreviewMini(template: selectedTemplate)
                            VStack(alignment: .leading) {
                                Text(selectedTemplate.rawValue)
                                    .font(.headline)
                                Text(selectedTemplate.previewDescription)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text("テンプレート")
                        .fontWeight(.bold)
                }

                // プレビュー
                if !markdownText.isEmpty {
                    Section {
                        let previewSlides = MarkdownParser.parse(markdownText)
                        HStack {
                            Image(systemName: "doc.text.magnifyingglass")
                                .foregroundStyle(Color.accentColor)
                            Text("\(previewSlides.count)枚のスライドに変換されます")
                                .font(.subheadline)
                        }

                        ForEach(Array(previewSlides.prefix(5).enumerated()), id: \.offset) { index, slide in
                            HStack(spacing: 8) {
                                Text("\(index + 1)")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)
                                Image(systemName: slide.layout.iconName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(slide.title)
                                    .font(.caption)
                                    .lineLimit(1)
                            }
                        }

                        if previewSlides.count > 5 {
                            Text("他 \(previewSlides.count - 5)枚...")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    } header: {
                        Text("プレビュー")
                            .fontWeight(.bold)
                    }
                }
            }
            .navigationTitle("Markdownインポート")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("インポート") {
                        importMarkdown()
                    }
                    .tint(.accentColor)
                    .disabled(markdownText.isEmpty)
                }
            }
            .sheet(isPresented: $showTemplateSelector) {
                TemplateSelectorView(selectedTemplate: $selectedTemplate)
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText, UTType(filenameExtension: "md") ?? .plainText],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
        }
    }

    // MARK: - Import Action

    private func importMarkdown() {
        let slides = MarkdownParser.parse(markdownText)
        guard !slides.isEmpty else { return }

        let effectiveTitle = title.isEmpty
            ? (slides.first?.title ?? "インポートされたプレゼン")
            : title

        _ = store.createFromSlides(
            title: effectiveTitle,
            template: selectedTemplate,
            slides: slides
        )
        dismiss()
    }

    // MARK: - File Import

    private func handleFileImport(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result,
              let url = urls.first else { return }

        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }

        if let content = try? String(contentsOf: url, encoding: .utf8) {
            markdownText = content
            if title.isEmpty {
                title = url.deletingPathExtension().lastPathComponent
            }
        }
    }
}
