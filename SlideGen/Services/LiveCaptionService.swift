import Foundation
import Speech
import SwiftUI

// MARK: - Live Caption Service
// 発表中のリアルタイム字幕 + LLMによる多言語翻訳

@MainActor
class LiveCaptionService: NSObject, ObservableObject {
    @Published var isListening = false
    @Published var currentCaption = ""
    @Published var translatedCaption = ""
    @Published var error: String?
    @Published var selectedLanguage: TranslationLanguage = .none

    enum TranslationLanguage: String, CaseIterable, Identifiable {
        case none       = "翻訳しない"
        case english    = "English"
        case chinese    = "中文"
        case korean     = "한국어"
        case spanish    = "Español"
        case french     = "Français"

        var id: String { rawValue }
        var locale: Locale? {
            switch self {
            case .none:    return nil
            case .english: return Locale(identifier: "en-US")
            case .chinese: return Locale(identifier: "zh-CN")
            case .korean:  return Locale(identifier: "ko-KR")
            case .spanish: return Locale(identifier: "es-ES")
            case .french:  return Locale(identifier: "fr-FR")
            }
        }
    }

    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine = AVAudioEngine()
    private var llmService: LLMService?
    private var translationTask: Task<Void, Never>?

    func configure(llmService: LLMService) {
        self.llmService = llmService
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "ja-JP"))
    }

    // MARK: - Start/Stop

    func startListening() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch status {
                case .authorized:
                    self.beginRecognition()
                case .denied, .restricted:
                    self.error = "音声認識の許可が必要です"
                case .notDetermined:
                    self.error = "音声認識の許可を確認中..."
                @unknown default:
                    break
                }
            }
        }
    }

    func stopListening() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        isListening = false
        translationTask?.cancel()
    }

    private func beginRecognition() {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            error = "音声認識が利用できません"
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            guard let request = recognitionRequest else { return }
            request.shouldReportPartialResults = true

            let inputNode = audioEngine.inputNode
            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, err in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString
                        self.currentCaption = text
                        if self.selectedLanguage != .none {
                            self.scheduleTranslation(text)
                        }
                    }
                    if err != nil || (result?.isFinal == true) {
                        self.stopListening()
                    }
                }
            }

            let format = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isListening = true
            error = nil
        } catch {
            self.error = "録音開始失敗: \(error.localizedDescription)"
        }
    }

    // MARK: - Translation (debounced)

    private func scheduleTranslation(_ text: String) {
        translationTask?.cancel()
        translationTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let llm = llmService,
                  selectedLanguage != .none else { return }
            let translated = await llm.translate(text: text, to: selectedLanguage.rawValue)
            self.translatedCaption = translated
        }
    }
}

// MARK: - Live Caption View

struct LiveCaptionView: View {
    let presentation: Presentation
    @EnvironmentObject var llmService: LLMService
    @Environment(\.dismiss) private var dismiss
    @StateObject private var service = LiveCaptionService()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 言語選択
                Picker("翻訳先", selection: $service.selectedLanguage) {
                    ForEach(LiveCaptionService.TranslationLanguage.allCases) { lang in
                        Text(lang.rawValue).tag(lang)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                Divider()

                // 字幕表示エリア
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !service.currentCaption.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("認識テキスト", systemImage: "waveform.and.mic")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(service.currentCaption)
                                    .font(.title3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding()
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }

                        if !service.translatedCaption.isEmpty && service.selectedLanguage != .none {
                            VStack(alignment: .leading, spacing: 6) {
                                Label(service.selectedLanguage.rawValue, systemImage: "globe")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(service.translatedCaption)
                                    .font(.title3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding()
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                        }

                        if service.currentCaption.isEmpty && !service.isListening {
                            VStack(spacing: 12) {
                                Image(systemName: "captions.bubble")
                                    .font(.system(size: 48))
                                    .foregroundStyle(.secondary)
                                Text("マイクボタンを押して字幕を開始")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                        }
                    }
                    .padding()
                }
                .scrollEdgeEffectStyle(.soft, for: .top)

                if let error = service.error {
                    Text(error).font(.caption).foregroundStyle(.red).padding()
                }

                // マイクボタン
                Button {
                    if service.isListening {
                        service.stopListening()
                    } else {
                        service.startListening()
                    }
                } label: {
                    Image(systemName: service.isListening ? "mic.fill" : "mic")
                        .font(.system(size: 32))
                        .foregroundStyle(service.isListening ? .white : .primary)
                        .padding(20)
                        .background(
                            service.isListening ? Color.red : Color.secondary.opacity(0.15),
                            in: Circle()
                        )
                }
                .padding(.bottom, 24)
            }
            .navigationTitle("ライブ字幕")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        service.stopListening()
                        dismiss()
                    }
                }
            }
            .onAppear {
                service.configure(llmService: llmService)
            }
        }
    }
}
