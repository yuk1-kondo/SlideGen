import SwiftUI

struct NewPresentationView: View {
    @EnvironmentObject var store: PresentationStore
    @EnvironmentObject var llmService: LLMService
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var prompt = ""
    @State private var selectedTemplate: SlideTemplate = .modern
    @State private var slideCount: Double = 5
    @State private var isGenerating = false
    @State private var showTemplateSelector = false

    var body: some View {
        NavigationStack {
            Form {
                // テーマ入力
                Section {
                    TextField("プレゼンテーションのタイトル", text: $title)
                        .font(.headline)
                } header: {
                    Text("タイトル")
                        .fontWeight(.bold)
                }

                Section {
                    TextEditor(text: $prompt)
                        .frame(minHeight: 100)
                        .overlay(alignment: .topLeading) {
                            if prompt.isEmpty {
                                Text("例: AIの歴史と未来について、初心者向けにわかりやすく説明するプレゼンを作成してください")
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 8)
                                    .allowsHitTesting(false)
                            }
                        }
                } header: {
                    Text("テーマ・内容")
                        .fontWeight(.bold)
                } footer: {
                    HStack {
                        Image(systemName: "sparkles")
                        Text("AIがテーマに沿ったスライドを自動生成します")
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

                // スライド枚数
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("スライド枚数")
                            Spacer()
                            Text("\(Int(slideCount))枚")
                                .fontWeight(.bold)
                                .foregroundStyle(Color.accentColor)
                        }
                        Slider(value: $slideCount, in: 3...15, step: 1)
                    }
                }
            }
            .navigationTitle("新規プレゼン")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await generateAndCreate() }
                    } label: {
                        if isGenerating {
                            ProgressView()
                        } else {
                            Label("生成", systemImage: "sparkles")
                        }
                    }
                    .tint(.accentColor)
                    .disabled(prompt.isEmpty || isGenerating)
                }
            }
            .sheet(isPresented: $showTemplateSelector) {
                TemplateSelectorView(selectedTemplate: $selectedTemplate)
            }
            .overlay {
                if isGenerating {
                    generatingOverlay
                }
            }
        }
    }

    // MARK: - Generating Overlay

    private var generatingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                Text(llmService.generationProgress)
                    .font(.headline)
                    .fontWeight(.bold)
                Text("しばらくお待ちください...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }

    // MARK: - Generation

    private func generateAndCreate() async {
        isGenerating = true
        defer { isGenerating = false }

        let effectiveTitle = title.isEmpty ? prompt.prefix(20) + "..." : title

        let slides = await llmService.generateSlides(
            from: prompt,
            template: selectedTemplate,
            slideCount: Int(slideCount)
        )

        var presentation = store.create(
            title: String(effectiveTitle),
            template: selectedTemplate
        )
        presentation.slides = slides
        store.update(presentation)

        dismiss()
    }
}

// MARK: - Template Preview Mini

struct TemplatePreviewMini: View {
    let template: SlideTemplate

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(template.backgroundColor)
            .frame(width: 48, height: 32)
            .overlay(
                VStack(spacing: 1) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(template.accentColor)
                        .frame(width: 24, height: 3)
                    RoundedRectangle(cornerRadius: 0.5)
                        .fill(template.bodyColor.opacity(0.4))
                        .frame(width: 32, height: 2)
                }
            )
            .shadow(color: .black.opacity(0.1), radius: 2)
    }
}
