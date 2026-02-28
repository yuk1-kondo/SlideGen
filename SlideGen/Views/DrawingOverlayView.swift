import SwiftUI

/// プレゼン中のレーザーポインター＆自由描画オーバーレイ
struct DrawingOverlayView: View {
    @Binding var isActive: Bool
    @Binding var mode: DrawingMode
    @State private var currentPath: [CGPoint] = []
    @State private var completedStrokes: [Stroke] = []
    @State private var laserPosition: CGPoint?
    @State private var laserTrail: [CGPoint] = []
    @State private var selectedColor: Color = .red
    @State private var lineWidth: CGFloat = 3

    enum DrawingMode: String {
        case laser = "レーザー"
        case pen = "ペン"
        case eraser = "消しゴム"
    }

    struct Stroke: Identifiable {
        let id = UUID()
        let points: [CGPoint]
        let color: Color
        let lineWidth: CGFloat
    }

    var body: some View {
        ZStack {
            // 描画キャンバス
            Canvas { context, size in
                // 完了済みストローク
                for stroke in completedStrokes {
                    drawStroke(stroke, in: &context)
                }

                // 現在描画中のストローク（ペンモード）
                if mode == .pen && !currentPath.isEmpty {
                    let stroke = Stroke(
                        points: currentPath,
                        color: selectedColor,
                        lineWidth: lineWidth
                    )
                    drawStroke(stroke, in: &context)
                }

                // レーザーポインター軌跡
                if mode == .laser {
                    drawLaserTrail(in: &context)
                    if let pos = laserPosition {
                        drawLaserDot(at: pos, in: &context)
                    }
                }
            }
            .allowsHitTesting(true)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        handleDrag(value.location)
                    }
                    .onEnded { _ in
                        handleDragEnd()
                    }
            )

            // ツールバー
            VStack {
                Spacer()
                toolBar
            }
        }
    }

    // MARK: - Drawing

    private func drawStroke(_ stroke: Stroke, in context: inout GraphicsContext) {
        guard stroke.points.count >= 2 else { return }
        var path = Path()
        path.move(to: stroke.points[0])
        for i in 1..<stroke.points.count {
            path.addLine(to: stroke.points[i])
        }
        context.stroke(
            path,
            with: .color(stroke.color),
            style: StrokeStyle(lineWidth: stroke.lineWidth, lineCap: .round, lineJoin: .round)
        )
    }

    private func drawLaserTrail(in context: inout GraphicsContext) {
        guard laserTrail.count >= 2 else { return }
        for i in 1..<laserTrail.count {
            let opacity = Double(i) / Double(laserTrail.count) * 0.6
            var path = Path()
            path.move(to: laserTrail[i - 1])
            path.addLine(to: laserTrail[i])
            let trailWidth = CGFloat(i) / CGFloat(laserTrail.count) * 4
            context.stroke(
                path,
                with: .color(.red.opacity(opacity)),
                style: StrokeStyle(lineWidth: trailWidth, lineCap: .round)
            )
        }
    }

    private func drawLaserDot(at position: CGPoint, in context: inout GraphicsContext) {
        // 外側グロー
        let glowRect = CGRect(x: position.x - 12, y: position.y - 12, width: 24, height: 24)
        context.fill(
            Path(ellipseIn: glowRect),
            with: .color(.red.opacity(0.3))
        )
        // 内側ドット
        let dotRect = CGRect(x: position.x - 6, y: position.y - 6, width: 12, height: 12)
        context.fill(
            Path(ellipseIn: dotRect),
            with: .color(.red)
        )
        // 中心白点
        let centerRect = CGRect(x: position.x - 2, y: position.y - 2, width: 4, height: 4)
        context.fill(
            Path(ellipseIn: centerRect),
            with: .color(.white)
        )
    }

    // MARK: - Drag Handling

    private func handleDrag(_ location: CGPoint) {
        switch mode {
        case .laser:
            laserPosition = location
            laserTrail.append(location)
            // 軌跡は最大30ポイント
            if laserTrail.count > 30 {
                laserTrail.removeFirst()
            }
        case .pen:
            currentPath.append(location)
        case .eraser:
            // 消しゴム: タッチ位置に近いストロークを削除
            let threshold: CGFloat = 20
            completedStrokes.removeAll { stroke in
                stroke.points.contains { point in
                    hypot(point.x - location.x, point.y - location.y) < threshold
                }
            }
        }
    }

    private func handleDragEnd() {
        switch mode {
        case .laser:
            withAnimation(.easeOut(duration: 0.5)) {
                laserPosition = nil
                laserTrail.removeAll()
            }
        case .pen:
            if currentPath.count >= 2 {
                let stroke = Stroke(
                    points: currentPath,
                    color: selectedColor,
                    lineWidth: lineWidth
                )
                completedStrokes.append(stroke)
            }
            currentPath.removeAll()
        case .eraser:
            break
        }
    }

    // MARK: - Tool Bar

    private var toolBar: some View {
        HStack(spacing: 16) {
            // モード選択
            modeButton(icon: "laser.burst", targetMode: .laser)
            modeButton(icon: "pencil.tip", targetMode: .pen)
            modeButton(icon: "eraser", targetMode: .eraser)

            Divider()
                .frame(height: 24)

            // ペンモード時のみ色選択
            if mode == .pen {
                colorButton(.red)
                colorButton(.blue)
                colorButton(.green)
                colorButton(.yellow)
                colorButton(.white)
            }

            Divider()
                .frame(height: 24)

            // 全消去
            Button {
                completedStrokes.removeAll()
            } label: {
                Image(systemName: "trash")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.9))
            }

            // 閉じる
            Button {
                isActive = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.clear, in: .capsule)
        .padding(.horizontal)
        .padding(.bottom, 60)
    }

    private func modeButton(icon: String, targetMode: DrawingMode) -> some View {
        Button {
            mode = targetMode
        } label: {
            Image(systemName: icon)
                .font(.body)
                .fontWeight(.medium)
                .foregroundStyle(mode == targetMode ? .red : .white.opacity(0.7))
        }
    }

    private func colorButton(_ color: Color) -> some View {
        Button {
            selectedColor = color
        } label: {
            Circle()
                .fill(color)
                .frame(width: selectedColor == color ? 24 : 18, height: selectedColor == color ? 24 : 18)
                .overlay(
                    Circle()
                        .stroke(.white, lineWidth: selectedColor == color ? 2 : 0)
                )
        }
    }
}
