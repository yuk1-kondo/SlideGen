import Foundation
import AVFoundation
import Speech
import SwiftUI

/// プレゼン練習モード: 録音→文字起こし→フィラーワード検出→フィードバック生成
@MainActor
class SpeakerCoachService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var isPaused = false
    @Published var transcribedText = ""
    @Published var elapsedSeconds = 0
    @Published var analysisResult: PracticeAnalysis?
    @Published var errorMessage: String?
    @Published var authorizationStatus: SpeechAuthStatus = .notDetermined

    enum SpeechAuthStatus {
        case notDetermined, authorized, denied, restricted
    }

    private var audioEngine: AVAudioEngine?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var speechRecognizer: SFSpeechRecognizer?
    private var timer: Timer?

    // フィラーワードリスト（日本語＋英語）
    static let fillerWords: [String] = [
        "えーと", "えーっと", "えっと", "あのー", "あの", "そのー", "その",
        "まぁ", "まあ", "なんか", "なんていうか", "ちょっと",
        "えー", "あー", "うーん", "うん", "ええと",
        "um", "uh", "like", "you know", "so", "basically", "actually",
        "well", "I mean", "kind of", "sort of"
    ]

    override init() {
        super.init()
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "ja-JP"))
    }

    // MARK: - Authorization

    func requestAuthorization() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                switch status {
                case .authorized:
                    self?.authorizationStatus = .authorized
                case .denied:
                    self?.authorizationStatus = .denied
                case .restricted:
                    self?.authorizationStatus = .restricted
                case .notDetermined:
                    self?.authorizationStatus = .notDetermined
                @unknown default:
                    self?.authorizationStatus = .denied
                }
            }
        }
    }

    // MARK: - Recording

    func startRecording() {
        guard authorizationStatus == .authorized else {
            errorMessage = "音声認識の権限が必要です"
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            audioEngine = AVAudioEngine()
            guard let audioEngine = audioEngine else { return }

            recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            guard let recognitionRequest = recognitionRequest else { return }

            recognitionRequest.shouldReportPartialResults = true

            recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { [weak self] result, error in
                guard let self = self else { return }
                if let result = result {
                    Task { @MainActor in
                        self.transcribedText = result.bestTranscription.formattedString
                    }
                }
                if error != nil {
                    Task { @MainActor in
                        self.stopRecording()
                    }
                }
            }

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                recognitionRequest.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()

            isRecording = true
            isPaused = false
            elapsedSeconds = 0
            transcribedText = ""
            analysisResult = nil
            startTimer()
        } catch {
            errorMessage = "録音を開始できませんでした: \(error.localizedDescription)"
        }
    }

    func stopRecording() {
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil
        audioEngine = nil

        isRecording = false
        isPaused = false
        stopTimer()

        // 分析を実行
        if !transcribedText.isEmpty {
            analysisResult = analyzeTranscription(transcribedText, durationSeconds: elapsedSeconds)
        }
    }

    // MARK: - Timer

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.elapsedSeconds += 1
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Analysis

    func analyzeTranscription(_ text: String, durationSeconds: Int) -> PracticeAnalysis {
        let lowered = text.lowercased()

        // フィラーワード検出
        var fillerCounts: [String: Int] = [:]
        for filler in Self.fillerWords {
            let count = countOccurrences(of: filler.lowercased(), in: lowered)
            if count > 0 {
                fillerCounts[filler] = count
            }
        }
        let totalFillers = fillerCounts.values.reduce(0, +)

        // ワード数（日本語は文字数ベースで概算）
        let wordCount = estimateWordCount(text)

        // スピーキングペース（WPM概算）
        let minutes = max(1, Double(durationSeconds) / 60.0)
        let wordsPerMinute = Double(wordCount) / minutes

        // ペース評価
        let paceRating: PracticeAnalysis.PaceRating = {
            if wordsPerMinute < 100 { return .slow }
            if wordsPerMinute > 200 { return .fast }
            return .good
        }()

        // フィラー率
        let fillerRate = wordCount > 0 ? Double(totalFillers) / Double(wordCount) * 100 : 0

        // 総合スコア（100点満点）
        let fillerPenalty = min(40.0, Double(totalFillers) * 3.0)
        let pacePenalty: Double = {
            switch paceRating {
            case .good: return 0
            case .slow: return 15
            case .fast: return 20
            }
        }()
        let durationBonus: Double = durationSeconds >= 30 ? 10 : 0
        let score = max(0, min(100, 100 - fillerPenalty - pacePenalty + durationBonus))

        // フィードバック生成
        let tips = generateTips(
            fillerCounts: fillerCounts,
            paceRating: paceRating,
            fillerRate: fillerRate,
            durationSeconds: durationSeconds
        )

        return PracticeAnalysis(
            transcription: text,
            durationSeconds: durationSeconds,
            wordCount: wordCount,
            wordsPerMinute: Int(wordsPerMinute),
            fillerCounts: fillerCounts,
            totalFillerCount: totalFillers,
            fillerRate: fillerRate,
            paceRating: paceRating,
            score: Int(score),
            tips: tips
        )
    }

    private func countOccurrences(of target: String, in text: String) -> Int {
        var count = 0
        var searchRange = text.startIndex..<text.endIndex
        while let range = text.range(of: target, options: .caseInsensitive, range: searchRange) {
            count += 1
            searchRange = range.upperBound..<text.endIndex
        }
        return count
    }

    private func estimateWordCount(_ text: String) -> Int {
        // 日本語は文字数÷2、英語はスペース区切りでカウント
        let japaneseChars = text.unicodeScalars.filter { $0.value >= 0x3000 && $0.value <= 0x9FFF }.count
        let englishWords = text.split(separator: " ").filter {
            $0.unicodeScalars.allSatisfy { $0.value < 0x3000 }
        }.count
        return japaneseChars / 2 + englishWords
    }

    private func generateTips(fillerCounts: [String: Int], paceRating: PracticeAnalysis.PaceRating, fillerRate: Double, durationSeconds: Int) -> [String] {
        var tips: [String] = []

        // フィラーワードの改善提案
        if let topFiller = fillerCounts.max(by: { $0.value < $1.value }) {
            tips.append("「\(topFiller.key)」が\(topFiller.value)回使われています。意識的に間を置くことで減らせます。")
        }

        if fillerRate > 5 {
            tips.append("フィラーワードが多めです。話す前に一呼吸置くことを試してみてください。")
        } else if fillerRate <= 2 && fillerRate > 0 {
            tips.append("フィラーワードの使用は少なめです。この調子を維持しましょう。")
        }

        // ペース
        switch paceRating {
        case .slow:
            tips.append("話すペースがやや遅いです。もう少しテンポよく話すと聴衆の集中力を保てます。")
        case .fast:
            tips.append("話すペースが速いです。重要なポイントでは意識的にゆっくり話しましょう。")
        case .good:
            tips.append("話すペースは適切です。聴衆にとって聞き取りやすい速度です。")
        }

        // 時間
        if durationSeconds < 30 {
            tips.append("練習時間が短いです。もう少し長めに練習すると、より正確な分析ができます。")
        }

        if tips.isEmpty {
            tips.append("素晴らしい発表です！自信を持ってプレゼンに臨みましょう。")
        }

        return tips
    }
}

// MARK: - Practice Analysis Result

struct PracticeAnalysis {
    enum PaceRating: String {
        case slow = "遅い"
        case good = "適切"
        case fast = "速い"

        var color: Color {
            switch self {
            case .slow: return .orange
            case .good: return .green
            case .fast: return .red
            }
        }

        var iconName: String {
            switch self {
            case .slow: return "tortoise.fill"
            case .good: return "checkmark.circle.fill"
            case .fast: return "hare.fill"
            }
        }
    }

    let transcription: String
    let durationSeconds: Int
    let wordCount: Int
    let wordsPerMinute: Int
    let fillerCounts: [String: Int]
    let totalFillerCount: Int
    let fillerRate: Double
    let paceRating: PaceRating
    let score: Int
    let tips: [String]

    var formattedDuration: String {
        let m = durationSeconds / 60
        let s = durationSeconds % 60
        return String(format: "%d:%02d", m, s)
    }

    var scoreColor: Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }
}
