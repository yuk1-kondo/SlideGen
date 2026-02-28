import SwiftUI

struct SpeakerCoachView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @StateObject private var coach = SpeakerCoachService()
    @State private var showResult = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                if let result = coach.analysisResult, showResult {
                    analysisResultView(result)
                } else {
                    recordingView
                }
            }
            .navigationTitle("スピーカーコーチ")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .onAppear {
                coach.requestAuthorization()
            }
        }
    }

    // MARK: - Recording View

    private var recordingView: some View {
        VStack(spacing: 24) {
            // プレゼン名
            Text(presentation.title)
                .font(.headline)
                .foregroundStyle(.secondary)

            Spacer()

            // 録音インジケーター
            recordingIndicator

            // 文字起こしプレビュー
            if !coach.transcribedText.isEmpty {
                transcriptionPreview
            }

            Spacer()

            // コントロールボタン
            recordingControls

            // 権限エラー
            if coach.authorizationStatus == .denied {
                Text("設定アプリから音声認識の権限を許可してください")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            if let error = coach.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .padding()
    }

    private var recordingIndicator: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(coach.isRecording ? Color.red.opacity(0.15) : Color.secondary.opacity(0.1))
                    .frame(width: 120, height: 120)

                if coach.isRecording {
                    Circle()
                        .fill(Color.red.opacity(0.08))
                        .frame(width: 160, height: 160)
                        .scaleEffect(coach.isRecording ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: coach.isRecording)
                }

                Image(systemName: coach.isRecording ? "waveform" : "mic.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(coach.isRecording ? .red : .secondary)
                    .symbolEffect(.variableColor.iterative, isActive: coach.isRecording)
            }

            // タイマー
            Text(formatTime(coach.elapsedSeconds))
                .font(.system(.title, design: .monospaced))
                .fontWeight(.medium)
                .foregroundStyle(coach.isRecording ? .primary : .secondary)
        }
    }

    private var transcriptionPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "text.quote")
                    .foregroundStyle(.secondary)
                Text("文字起こし")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            ScrollView {
                Text(coach.transcribedText)
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 120)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var recordingControls: some View {
        HStack(spacing: 32) {
            if coach.isRecording {
                // 停止ボタン
                Button {
                    coach.stopRecording()
                    if coach.analysisResult != nil {
                        withAnimation { showResult = true }
                    }
                } label: {
                    Label("停止", systemImage: "stop.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(.red, in: .capsule)
                }
            } else {
                // 開始ボタン
                Button {
                    coach.startRecording()
                } label: {
                    Label("練習開始", systemImage: "mic.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(coach.authorizationStatus == .authorized ? Color.accentColor : .gray, in: .capsule)
                }
                .disabled(coach.authorizationStatus != .authorized)
            }
        }
    }

    // MARK: - Analysis Result View

    private func analysisResultView(_ result: PracticeAnalysis) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                // スコアカード
                scoreCard(result)

                // 統計
                statsGrid(result)

                // フィラーワード詳細
                if !result.fillerCounts.isEmpty {
                    fillerDetailCard(result)
                }

                // 改善ヒント
                tipsCard(result)

                // 文字起こし
                transcriptionCard(result)

                // もう一度ボタン
                Button {
                    withAnimation {
                        showResult = false
                        coach.analysisResult = nil
                    }
                } label: {
                    Label("もう一度練習", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(Color.accentColor, in: .capsule)
                }
                .padding(.top, 8)
            }
            .padding()
        }
    }

    private func scoreCard(_ result: PracticeAnalysis) -> some View {
        VStack(spacing: 12) {
            Text("総合スコア")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            ZStack {
                Circle()
                    .stroke(result.scoreColor.opacity(0.2), lineWidth: 12)
                    .frame(width: 100, height: 100)

                Circle()
                    .trim(from: 0, to: CGFloat(result.score) / 100.0)
                    .stroke(result.scoreColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(-90))

                Text("\(result.score)")
                    .font(.system(.largeTitle, design: .rounded))
                    .fontWeight(.bold)
                    .foregroundStyle(result.scoreColor)
            }

            Text(scoreLabel(result.score))
                .font(.headline)
                .foregroundStyle(result.scoreColor)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func statsGrid(_ result: PracticeAnalysis) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            statItem(icon: "clock", title: "時間", value: result.formattedDuration)
            statItem(icon: "textformat.size", title: "語数", value: "\(result.wordCount)")
            statItem(icon: result.paceRating.iconName, title: "ペース", value: "\(result.wordsPerMinute) WPM", color: result.paceRating.color)
            statItem(icon: "exclamationmark.bubble", title: "フィラー", value: "\(result.totalFillerCount)回", color: result.totalFillerCount > 5 ? .orange : .green)
        }
    }

    private func statItem(icon: String, title: String, value: String, color: Color = .primary) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .fontWeight(.semibold)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func fillerDetailCard(_ result: PracticeAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "exclamationmark.bubble.fill")
                    .foregroundStyle(.orange)
                Text("フィラーワード詳細")
                    .font(.headline)
                Spacer()
            }

            let sorted = result.fillerCounts.sorted { $0.value > $1.value }
            ForEach(sorted, id: \.key) { filler, count in
                HStack {
                    Text("「\(filler)」")
                        .font(.subheadline)
                    Spacer()
                    Text("\(count)回")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func tipsCard(_ result: PracticeAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(.yellow)
                Text("改善ヒント")
                    .font(.headline)
                Spacer()
            }

            ForEach(result.tips, id: \.self) { tip in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "arrow.right.circle.fill")
                        .foregroundStyle(.blue)
                        .font(.caption)
                        .padding(.top, 2)
                    Text(tip)
                        .font(.subheadline)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func transcriptionCard(_ result: PracticeAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "text.quote")
                    .foregroundStyle(.secondary)
                Text("文字起こし全文")
                    .font(.headline)
                Spacer()
            }

            Text(result.transcription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Helpers

    private func formatTime(_ seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%d:%02d", m, s)
    }

    private func scoreLabel(_ score: Int) -> String {
        if score >= 90 { return "素晴らしい！" }
        if score >= 80 { return "良い発表です" }
        if score >= 60 { return "もう少し練習を" }
        return "改善の余地あり"
    }
}
