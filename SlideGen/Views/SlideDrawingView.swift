import SwiftUI
import PencilKit

// MARK: - PKCanvasView UIViewRepresentable

struct PencilCanvasView: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    @Binding var toolPicker: PKToolPicker?
    var isEditable: Bool

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawing = drawing
        canvas.isOpaque = false
        canvas.backgroundColor = .clear
        canvas.drawingPolicy = .anyInput
        canvas.delegate = context.coordinator
        canvas.isUserInteractionEnabled = isEditable
        return canvas
    }

    func updateUIView(_ canvasView: PKCanvasView, context: Context) {
        // 外部から描画データが変更された場合のみ更新（ループ防止）
        if canvasView.drawing.dataRepresentation() != drawing.dataRepresentation() {
            canvasView.drawing = drawing
        }
        canvasView.isUserInteractionEnabled = isEditable

        if isEditable {
            if let picker = toolPicker {
                picker.setVisible(true, forFirstResponder: canvasView)
                picker.addObserver(canvasView)
                canvasView.becomeFirstResponder()
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilCanvasView

        init(_ parent: PencilCanvasView) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
        }
    }
}

// MARK: - SlideDrawingView（描画エディタ画面）

struct SlideDrawingView: View {
    let slide: Slide
    let presentation: Presentation
    let onSave: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var drawing: PKDrawing
    @State private var toolPicker: PKToolPicker?
    @State private var showClearConfirm = false

    init(slide: Slide, presentation: Presentation, onSave: @escaping (Data) -> Void) {
        self.slide = slide
        self.presentation = presentation
        self.onSave = onSave

        // 既存の描画データがあればロード
        if let data = slide.drawingData,
           let existingDrawing = try? PKDrawing(data: data) {
            _drawing = State(initialValue: existingDrawing)
        } else {
            _drawing = State(initialValue: PKDrawing())
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // 背景: スライドプレビュー（描画の下に表示）
                slideBackground

                // PencilKit キャンバス
                PencilCanvasView(
                    drawing: $drawing,
                    toolPicker: $toolPicker,
                    isEditable: true
                )
            }
            .navigationTitle("描画")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") {
                        dismiss()
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    // 全消去
                    Button {
                        showClearConfirm = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(drawing.strokes.isEmpty)

                    // 保存
                    Button("保存") {
                        saveDrawing()
                    }
                    .fontWeight(.semibold)
                    .tint(.accentColor)
                }
            }
            .confirmationDialog("描画を全て消去しますか？", isPresented: $showClearConfirm, titleVisibility: .visible) {
                Button("全て消去", role: .destructive) {
                    drawing = PKDrawing()
                }
                Button("キャンセル", role: .cancel) {}
            }
            .onAppear {
                setupToolPicker()
            }
        }
    }

    // MARK: - Slide Background

    private var slideBackground: some View {
        GeometryReader { geometry in
            SlidePreviewCard(slide: slide, presentation: presentation)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
                .allowsHitTesting(false)
        }
    }

    // MARK: - Actions

    private func setupToolPicker() {
        let picker = PKToolPicker()
        self.toolPicker = picker
    }

    private func saveDrawing() {
        let data = drawing.dataRepresentation()
        onSave(data)
        dismiss()
    }
}

// MARK: - Drawing Thumbnail (for SlidePreviewCard overlay)

struct DrawingThumbnailView: View {
    let drawingData: Data
    let size: CGSize

    var body: some View {
        if let drawing = try? PKDrawing(data: drawingData) {
            let image = drawing.image(from: drawing.bounds, scale: UITraitCollection.current.displayScale)
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: size.width, height: size.height)
                .allowsHitTesting(false)
        }
    }
}
