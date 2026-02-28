import SwiftUI
import PDFKit

struct ExportView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @State private var isExporting = false
    @State private var exportedURL: URL?
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // プレビュー
                Image(systemName: "doc.richtext")
                    .font(.system(size: 60))
                    .foregroundStyle(Color.accentColor)

                VStack(spacing: 8) {
                    Text(presentation.title)
                        .font(.title2)
                        .fontWeight(.bold)

                    Text("\(presentation.slides.count)枚のスライド")
                        .foregroundStyle(.secondary)
                }

                // エクスポートボタン
                VStack(spacing: 12) {
                    Button {
                        Task { await exportAsPDF() }
                    } label: {
                        Label("PDFで書き出し", systemImage: "doc.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .disabled(isExporting)

                    Button {
                        Task { await exportAsImages() }
                    } label: {
                        Label("画像で書き出し", systemImage: "photo.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .disabled(isExporting)
                }
                .padding(.horizontal)

                if isExporting {
                    ProgressView("書き出し中...")
                }

                Spacer()
            }
            .padding(.top, 32)
            .navigationTitle("書き出し")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = exportedURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    // MARK: - PDF Export

    @MainActor
    private func exportAsPDF() async {
        isExporting = true
        defer { isExporting = false }

        let pageSize = CGSize(width: 792, height: 446) // 16:9 ratio
        let renderer = ImageRenderer(
            content: VStack(spacing: 0) {
                ForEach(presentation.slides) { slide in
                    SlidePreviewCard(slide: slide, presentation: presentation)
                        .frame(width: pageSize.width, height: pageSize.height)
                }
            }
        )
        renderer.scale = 2.0

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(presentation.title).pdf")

        // 各スライドを個別にレンダリングしてPDFに合成
        let pdfDocument = PDFDocument()

        for (index, slide) in presentation.slides.enumerated() {
            let slideRenderer = ImageRenderer(
                content: SlidePreviewCard(slide: slide, presentation: presentation)
                    .frame(width: pageSize.width, height: pageSize.height)
            )
            slideRenderer.scale = 2.0

            if let uiImage = slideRenderer.uiImage {
                if let pdfPage = PDFPage(image: uiImage) {
                    pdfDocument.insert(pdfPage, at: index)
                }
            }
        }

        pdfDocument.write(to: tempURL)
        exportedURL = tempURL
        showShareSheet = true
    }

    // MARK: - Image Export

    @MainActor
    private func exportAsImages() async {
        isExporting = true
        defer { isExporting = false }

        var imageURLs: [URL] = []
        let pageSize = CGSize(width: 1920, height: 1080)

        for (index, slide) in presentation.slides.enumerated() {
            let renderer = ImageRenderer(
                content: SlidePreviewCard(slide: slide, presentation: presentation)
                    .frame(width: pageSize.width, height: pageSize.height)
            )
            renderer.scale = 1.0

            if let uiImage = renderer.uiImage,
               let data = uiImage.pngData() {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("slide_\(index + 1).png")
                try? data.write(to: url)
                imageURLs.append(url)
            }
        }

        if let firstURL = imageURLs.first {
            exportedURL = firstURL
            showShareSheet = true
        }
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
