import Foundation
import AVFoundation
import SwiftUI

// MARK: - Rehearsal Recording Service
// AVFoundation を使って画面録音 (ReplayKit) + 音声録音を組み合わせ

import ReplayKit

@MainActor
class RehearsalRecordingService: NSObject, ObservableObject {
    static let shared = RehearsalRecordingService()

    @Published var isRecording = false
    @Published var recordingURL: URL?
    @Published var elapsedSeconds: Int = 0
    @Published var error: String?

    private let recorder = RPScreenRecorder.shared()
    private var timer: Timer?

    private override init() {
        super.init()
    }

    var isAvailable: Bool { recorder.isAvailable }

    // MARK: - Recording Control

    func startRecording() {
        guard !isRecording else { return }
        guard recorder.isAvailable else {
            error = "画面録画はこの端末では利用できません"
            return
        }
        error = nil

        recorder.isMicrophoneEnabled = true
        recorder.startRecording { [weak self] err in
            Task { @MainActor [weak self] in
                if let err {
                    self?.error = "録画開始失敗: \(err.localizedDescription)"
                } else {
                    self?.isRecording = true
                    self?.elapsedSeconds = 0
                    self?.startTimer()
                }
            }
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        stopTimer()

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("rehearsal_\(Date().timeIntervalSince1970).mp4")

        recorder.stopRecording(withOutput: outputURL) { [weak self] err in
            Task { @MainActor [weak self] in
                self?.isRecording = false
                if let err {
                    self?.error = "録画停止失敗: \(err.localizedDescription)"
                } else {
                    self?.recordingURL = outputURL
                }
            }
        }
    }

    func discardRecording() {
        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordingURL = nil
        elapsedSeconds = 0
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.elapsedSeconds += 1
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - Rehearsal Recording View

struct RehearsalRecordingView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var service = RehearsalRecordingService.shared
    @State private var showShareSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // スライドサムネイル
                if !presentation.slides.isEmpty {
                    SlidePreviewCard(
                        slide: presentation.slides[0],
                        presentation: presentation
                    )
                    .frame(width: 240, height: 135)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 8)
                }

                // タイマー
                VStack(spacing: 8) {
                    Text(formattedTime)
                        .font(.system(size: 56, weight: .bold, design: .monospaced))
                        .foregroundStyle(service.isRecording ? .red : .primary)

                    if service.isRecording {
                        HStack(spacing: 6) {
                            Circle().fill(.red).frame(width: 8, height: 8)
                                .opacity(0.8)
                            Text("録画中")
                                .font(.subheadline)
                                .foregroundStyle(.red)
                        }
                    } else if service.recordingURL != nil {
                        Text("録画完了")
                            .font(.subheadline)
                            .foregroundStyle(.green)
                    }
                }

                if let error = service.error {
                    Text(error).font(.caption).foregroundStyle(.red)
                        .multilineTextAlignment(.center).padding(.horizontal)
                }

                // コントロールボタン
                if service.recordingURL != nil {
                    VStack(spacing: 12) {
                        Button {
                            showShareSheet = true
                        } label: {
                            Label("録画を共有", systemImage: "square.and.arrow.up")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)

                        Button(role: .destructive) {
                            service.discardRecording()
                        } label: {
                            Label("削除", systemImage: "trash")
                        }
                    }
                    .padding(.horizontal)
                } else {
                    Button {
                        if service.isRecording {
                            service.stopRecording()
                        } else {
                            service.startRecording()
                        }
                    } label: {
                        Image(systemName: service.isRecording ? "stop.circle.fill" : "record.circle")
                            .font(.system(size: 72))
                            .foregroundStyle(service.isRecording ? .red : .primary)
                    }
                    .disabled(!service.isAvailable)
                }

                if !service.isAvailable {
                    Text("画面録画はシミュレーターでは利用できません")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("リハーサル録画")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        if service.isRecording { service.stopRecording() }
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = service.recordingURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    private var formattedTime: String {
        let m = service.elapsedSeconds / 60
        let s = service.elapsedSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }
}

// Note: ShareSheet is defined in ExportView.swift
