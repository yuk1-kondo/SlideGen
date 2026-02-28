import SwiftUI
import Vision
import AVFoundation

// MARK: - Camera Import View
// カメラでホワイトボード/メモを撮影 → Vision OCR → LLMでスライド変換

struct CameraImportView: View {
    @EnvironmentObject var store: PresentationStore
    @EnvironmentObject var llmService: LLMService
    @Environment(\.dismiss) private var dismiss

    @State private var capturedImage: UIImage?
    @State private var recognizedText = ""
    @State private var generatedSlides: [Slide] = []
    @State private var isProcessing = false
    @State private var showCamera = false
    @State private var errorMessage: String?
    @State private var titleText = "カメラインポート"
    @State private var phase: ImportPhase = .capture

    enum ImportPhase { case capture, ocr, generate, confirm }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // ステップインジケーター
                stepIndicator

                Group {
                    switch phase {
                    case .capture:  capturePhaseView
                    case .ocr:      ocrPhaseView
                    case .generate: generatePhaseView
                    case .confirm:  confirmPhaseView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("カメラからインポート")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPickerView(image: $capturedImage)
                    .ignoresSafeArea()
            }
            .onChange(of: capturedImage) {
                if capturedImage != nil {
                    Task { await runOCR() }
                }
            }
        }
    }

    // MARK: - Step Indicator

    private var stepIndicator: some View {
        HStack(spacing: 0) {
            ForEach(Array(["撮影", "テキスト認識", "スライド生成", "確認"].enumerated()), id: \.offset) { i, label in
                let isCurrent = phaseIndex == i
                let isDone = phaseIndex > i
                HStack(spacing: 4) {
                    Circle()
                        .fill(isDone ? Color.green : isCurrent ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                    Text(label)
                        .font(.caption2)
                        .foregroundStyle(isCurrent ? .primary : .secondary)
                }
                if i < 3 {
                    Spacer()
                    Rectangle()
                        .fill(isDone ? Color.green : Color.secondary.opacity(0.2))
                        .frame(height: 1)
                    Spacer()
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.thinMaterial)
    }

    private var phaseIndex: Int {
        switch phase {
        case .capture: return 0
        case .ocr: return 1
        case .generate: return 2
        case .confirm: return 3
        }
    }

    // MARK: - Phases

    private var capturePhaseView: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 80))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text("ホワイトボード・メモを撮影")
                    .font(.title3).fontWeight(.bold)
                Text("テキストが含まれた画像をカメラで撮影すると\nAIがスライドに変換します")
                    .font(.body).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let error = errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Button {
                showCamera = true
            } label: {
                Label("カメラを起動", systemImage: "camera.fill")
                    .font(.headline)
                    .padding(.horizontal, 32).padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)

            Spacer()
        }
        .padding()
    }

    private var ocrPhaseView: some View {
        VStack(spacing: 20) {
            if let image = capturedImage {
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .frame(maxHeight: 250)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal)
            }

            if isProcessing {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("テキストを認識中...")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            } else if !recognizedText.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("認識されたテキスト")
                        .font(.caption).foregroundStyle(.secondary)
                    ScrollView {
                        Text(recognizedText)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 150)
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal)

                    Button {
                        Task { await generateSlides() }
                    } label: {
                        Label("スライドを生成", systemImage: "sparkles")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .padding(.horizontal)
                }
            }
        }
        .padding(.top)
    }

    private var generatePhaseView: some View {
        VStack(spacing: 20) {
            ProgressView().scaleEffect(1.5)
            Text("AIがスライドを生成中...")
                .font(.headline).foregroundStyle(.secondary)
        }
    }

    private var confirmPhaseView: some View {
        VStack(spacing: 0) {
            Form {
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

            Button {
                createPresentation()
            } label: {
                Label("プレゼンを作成", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .padding()
        }
    }

    // MARK: - Actions

    private func runOCR() async {
        guard let image = capturedImage,
              let cgImage = image.cgImage else { return }
        isProcessing = true
        phase = .ocr

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ja", "en"]
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            let observations = request.results ?? []
            recognizedText = observations
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n")
        } catch {
            errorMessage = "テキスト認識失敗: \(error.localizedDescription)"
        }

        isProcessing = false
    }

    private func generateSlides() async {
        phase = .generate
        let slides = await llmService.generateSlidesFromText(recognizedText)
        generatedSlides = slides
        phase = .confirm
    }

    private func createPresentation() {
        _ = store.createFromSlides(title: titleText, template: .modern, slides: generatedSlides)
        dismiss()
    }
}

// MARK: - Camera Picker (UIImagePickerController wrapper)

struct CameraPickerView: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPickerView
        init(_ parent: CameraPickerView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.image = info[.originalImage] as? UIImage
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
