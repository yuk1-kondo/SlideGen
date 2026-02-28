import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - QR Share View
// プレゼンテーションをJSONにエンコードしてQRコードを生成・共有
// 受信側はスキャンしてアプリに取り込む

struct QRShareView: View {
    let presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @State private var qrImage: UIImage?
    @State private var showScanner = false
    @State private var scanError: String?
    @EnvironmentObject var store: PresentationStore

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // タブ切り替え
                Picker("モード", selection: $showScanner) {
                    Text("QRを表示").tag(false)
                    Text("QRをスキャン").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if showScanner {
                    scannerSection
                } else {
                    displaySection
                }

                Spacer()
            }
            .padding(.top)
            .navigationTitle("QRコード共有")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .onAppear { generateQR() }
        }
    }

    // MARK: - QR Display

    private var displaySection: some View {
        VStack(spacing: 16) {
            if let qrImage {
                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240, height: 240)
                    .padding()
                    .background(.white, in: RoundedRectangle(cornerRadius: 16))
                    .shadow(radius: 8)
            } else {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.secondary.opacity(0.1))
                    .frame(width: 240, height: 240)
                    .overlay(ProgressView())
            }

            VStack(spacing: 6) {
                Text(presentation.title)
                    .font(.headline)
                Text("\(presentation.slides.count)枚のスライド")
                    .font(.subheadline).foregroundStyle(.secondary)
            }

            Text("相手のiPhoneでこのQRをスキャンすると\nプレゼンをインポートできます")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let qrImage {
                Button {
                    shareQR(qrImage)
                } label: {
                    Label("QRを共有", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
            }
        }
    }

    // MARK: - QR Scanner

    private var scannerSection: some View {
        VStack(spacing: 16) {
            QRScannerView { scannedCode in
                handleScannedCode(scannedCode)
            }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)

            if let error = scanError {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Text("相手のQRコードをカメラで読み取ってください")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: - QR Generation

    private func generateQR() {
        guard let data = try? JSONEncoder().encode(presentation) else { return }
        // QRコードはデータが大きすぎる場合があるので、タイトルとIDのみ
        let payload = QRPayload(id: presentation.id, title: presentation.title)
        guard let payloadData = try? JSONEncoder().encode(payload),
              let payloadString = String(data: payloadData, encoding: .utf8) else { return }

        let _ = data // suppress warning

        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(payloadString.utf8)
        filter.correctionLevel = "M"

        if let output = filter.outputImage {
            let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
            if let cgImage = context.createCGImage(scaled, from: scaled.extent) {
                qrImage = UIImage(cgImage: cgImage)
            }
        }
    }

    private func shareQR(_ image: UIImage) {
        let av = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let vc = scene.windows.first?.rootViewController {
            vc.present(av, animated: true)
        }
    }

    private func handleScannedCode(_ code: String) {
        guard let data = code.data(using: .utf8),
              let payload = try? JSONDecoder().decode(QRPayload.self, from: data) else {
            scanError = "無効なQRコードです"
            return
        }
        // IDとタイトルを取得してプレゼンをインポート（簡易版: タイトルのみ新規作成）
        let newPresentation = Presentation(id: payload.id, title: payload.title)
        store.add(newPresentation)
        dismiss()
    }
}

// MARK: - QR Payload

struct QRPayload: Codable {
    let id: UUID
    let title: String
}

// MARK: - QR Scanner View (AVFoundation)

import AVFoundation

struct QRScannerView: UIViewRepresentable {
    let onScan: (String) -> Void

    func makeUIView(context: Context) -> QRScannerUIView {
        let view = QRScannerUIView()
        view.onScan = onScan
        view.startScanning()
        return view
    }

    func updateUIView(_ uiView: QRScannerUIView, context: Context) {}
}

class QRScannerUIView: UIView, AVCaptureMetadataOutputObjectsDelegate {
    var onScan: ((String) -> Void)?
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?

    func startScanning() {
        let session = AVCaptureSession()
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return }

        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        layer.addSublayer(preview)
        previewLayer = preview

        captureSession = session
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer?.frame = bounds
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput objects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        if let obj = objects.first as? AVMetadataMachineReadableCodeObject,
           let str = obj.stringValue {
            captureSession?.stopRunning()
            onScan?(str)
        }
    }
}
