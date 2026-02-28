import SwiftUI
import Speech
import AVFoundation

/// 音声入力でプレゼンテーション内容を話し、LLMでスライドを自動生成するビュー
struct VoiceInputView: View {
    @EnvironmentObject var store: PresentationStore
    @EnvironmentObject var llmService: LLMService
    @Environment(\.dismiss) private var dismiss

    @State private var isRecording = false
    @State private var transcribedText = ""
    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var selectedTemplate: SlideTemplate = .modern
    @State private var slideCount = 5
    @State private var showTemplateSelector = false
    @State private var generatedPresentation: Presentation?
    @State private var showResult = false

    // Speech Recognition
    @State private var audioEngine: AVAudioEngine?
    @State private var recognitionTask: SFSpeechRecognitionTask?
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @State private var authStatus: AuthStatus = .notDetermined

    enum AuthStatus {
        case notDetermined, authorized, denied
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // ヘッダー説明
                    headerSection

                    // 音声認識結果テキスト
                    transcriptionSection

                    // 設定セクション
                    settingsSection

                    // アクションボタン
                    actionButtons
                }
                .padding()
            }
            .navigationTitle("音声入力")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .sheet(isPresented: $showTemplateSelector) {
                TemplateSelectorView(selectedTemplate: $selectedTemplate)
            }
            .alert("エラー", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .onAppear {
                requestAuthorization()
            }
            .onDisappear {
                stopRecording()
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 12) {
            Image(systemName: "mic.badge.plus")
                .font(.system(size: 40))
                .foregroundStyle(.tint)

            Text("プレゼンの内容を話してください")
                .font(.headline)

            Text("音声をテキストに変換し、AIがスライドを自動生成します")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    // MARK: - Transcription

    private var transcriptionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("認識テキスト")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)

                Spacer()

                if !transcribedText.isEmpty {
                    Button("クリア") {
                        transcribedText = ""
                    }
                    .font(.caption)
                    .tint(.red)
                }
            }

            ZStack(alignment: .topLeading) {
                // 編集可能テキストエリア
                TextEditor(text: $transcribedText)
                    .frame(minHeight: 150, maxHeight: 250)
                    .scrollContentBackground(.hidden)

                if transcribedText.isEmpty && !isRecording {
                    Text("ここに音声認識の結果が表示されます\n\n手動でテキストを入力・編集することもできます")
                        .font(.body)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 4)
                        .allowsHitTesting(false)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isRecording ? Color.red.opacity(0.5) : Color.clear, lineWidth: 2)
            )

            if isRecording {
                HStack(spacing: 6) {
                    Circle()
                        .fill(.red)
                        .frame(width: 8, height: 8)
                    Text("録音中...")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    // MARK: - Settings

    private var settingsSection: some View {
        VStack(spacing: 12) {
            // テンプレート選択
            HStack {
                Label("テンプレート", systemImage: "paintpalette")
                    .font(.subheadline)

                Spacer()

                Button {
                    showTemplateSelector = true
                } label: {
                    Text(selectedTemplate.rawValue)
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .glassEffect(.regular, in: .capsule)
                }
            }

            Divider()

            // スライド枚数
            HStack {
                Label("スライド枚数", systemImage: "rectangle.stack")
                    .font(.subheadline)

                Spacer()

                Picker("枚数", selection: $slideCount) {
                    ForEach(3...10, id: \.self) { count in
                        Text("\(count)枚").tag(count)
                    }
                }
                .pickerStyle(.menu)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.ultraThinMaterial)
        )
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            // 録音ボタン
            recordButton

            // 生成ボタン
            if !transcribedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                generateButton
            }
        }
    }

    private var recordButton: some View {
        Button {
            if isRecording {
                stopRecording()
            } else {
                startRecording()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isRecording ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.title2)
                Text(isRecording ? "録音停止" : "録音開始")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(isRecording ? .red : .accentColor)
        .buttonBorderShape(.capsule)
        .disabled(authStatus == .denied)
    }

    private var generateButton: some View {
        Button {
            Task {
                await generateSlides()
            }
        } label: {
            HStack(spacing: 8) {
                if isGenerating {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(isGenerating ? "生成中..." : "スライドを生成")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .disabled(isGenerating || isRecording)
    }

    // MARK: - Speech Recognition

    private func requestAuthorization() {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                switch status {
                case .authorized:
                    authStatus = .authorized
                case .denied, .restricted:
                    authStatus = .denied
                    errorMessage = "音声認識の権限が必要です。設定から許可してください。"
                case .notDetermined:
                    authStatus = .notDetermined
                @unknown default:
                    authStatus = .denied
                }
            }
        }
    }

    private func startRecording() {
        guard authStatus == .authorized else {
            errorMessage = "音声認識の権限がありません"
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true

            let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ja-JP"))
            let inputNode = engine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            let task = recognizer?.recognitionTask(with: request) { [self] result, error in
                if let result = result {
                    DispatchQueue.main.async {
                        self.transcribedText = result.bestTranscription.formattedString
                    }
                }
                if let error = error {
                    DispatchQueue.main.async {
                        // 録音停止時のキャンセルエラーは無視
                        if (error as NSError).code != 216 {
                            self.errorMessage = "音声認識エラー: \(error.localizedDescription)"
                        }
                    }
                }
            }

            engine.prepare()
            try engine.start()

            self.audioEngine = engine
            self.recognitionRequest = request
            self.recognitionTask = task
            self.isRecording = true
        } catch {
            errorMessage = "録音の開始に失敗しました: \(error.localizedDescription)"
        }
    }

    private func stopRecording() {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()

        audioEngine = nil
        recognitionRequest = nil
        recognitionTask = nil
        isRecording = false

        try? AVAudioSession.sharedInstance().setActive(false)
    }

    // MARK: - Slide Generation

    private func generateSlides() async {
        let text = transcribedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        isGenerating = true
        defer { isGenerating = false }

        // LLMサービスでスライド生成
        let prompt = "以下の内容からプレゼンテーションスライドを\(slideCount)枚作成してください:\n\n\(text)"
        let slides = await llmService.generateSlides(
            from: prompt,
            template: selectedTemplate,
            slideCount: slideCount
        )

        guard !slides.isEmpty else {
            errorMessage = "スライドの生成に失敗しました。もう一度お試しください。"
            return
        }

        // プレゼンテーションを作成して保存
        let title = extractTitle(from: text)
        let presentation = Presentation(
            title: title,
            slides: slides,
            template: selectedTemplate
        )
        store.add(presentation)
        dismiss()
    }

    /// テキストの先頭部分からタイトルを抽出
    private func extractTitle(from text: String) -> String {
        let firstLine = text.components(separatedBy: CharacterSet.newlines).first ?? text
        let trimmed = String(firstLine.prefix(30))
        if trimmed.count < firstLine.count {
            return trimmed + "..."
        }
        return trimmed.isEmpty ? "音声入力プレゼン" : trimmed
    }
}
