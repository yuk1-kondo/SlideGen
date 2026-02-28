import SwiftUI

struct SlideEditorView: View {
    @EnvironmentObject var store: PresentationStore
    @EnvironmentObject var llmService: LLMService
    @State var presentation: Presentation
    @State private var currentSlideIndex = 0
    @State private var showSlideList = false
    @State private var editingSlide: Slide?
    @State private var showExportSheet = false
    @State private var showTemplateChange = false
    @State private var showPresentation = false
    @State private var showAIEdit = false
    @State private var showColorSettings = false
    @State private var slideCopyTarget: Slide?
    @State private var slideMoveTarget: Slide?
    // Undo/Redo
    @State private var undoStack: [Presentation] = []
    @State private var redoStack: [Presentation] = []
    // フェーズ2 機能
    @State private var showDrawingEditor = false
    @State private var showSpeakerCoach = false
    @State private var showCollaboration = false
    @State private var showPresenterView = false
    @ObservedObject private var displayManager = ExternalDisplayManager.shared
    // フェーズ3 機能
    @State private var showDesignScore = false
    @State private var showPPTXExport = false
    @State private var showQRShare = false
    @State private var showRehearsal = false

    init(presentation: Presentation) {
        _presentation = State(initialValue: presentation)
    }

    var body: some View {
        VStack(spacing: 0) {
            // スライドプレビュー
            slidePreview

            // ナビゲーションバー
            slideNavigationBar

            // スライドサムネイル一覧
            if showSlideList {
                slideThumbnailList
            }
        }
        .navigationTitle(presentation.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
        .toolbar {
            // プライマリアクション: プレゼン再生（ティント付きで分離）
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showPresentation = true
                } label: {
                    Image(systemName: "play.fill")
                }
                .tint(.accentColor)
                .disabled(presentation.slides.isEmpty)
            }

            // セカンダリアクション: グループ化
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    addNewSlide()
                } label: {
                    Image(systemName: "plus.rectangle")
                }

                Menu {
                    // Undo/Redo
                    Button {
                        undo()
                    } label: {
                        Label("元に戻す", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(undoStack.isEmpty)

                    Button {
                        redo()
                    } label: {
                        Label("やり直す", systemImage: "arrow.uturn.forward")
                    }
                    .disabled(redoStack.isEmpty)

                    Divider()

                    Button {
                        showTemplateChange = true
                    } label: {
                        Label("テンプレート変更", systemImage: "paintpalette")
                    }

                    Button {
                        showColorSettings = true
                    } label: {
                        Label("カスタムカラー", systemImage: "paintbrush")
                    }

                    // トランジション選択
                    Menu {
                        ForEach(SlideTransition.allCases) { transition in
                            Button {
                                pushUndo()
                                presentation.transition = transition
                                store.update(presentation)
                            } label: {
                                Label {
                                    Text(transition.rawValue)
                                } icon: {
                                    Image(systemName: transition.iconName)
                                }
                            }
                        }
                    } label: {
                        Label("トランジション: \(presentation.transition.rawValue)", systemImage: "wand.and.stars")
                    }

                    Button {
                        showAIEdit = true
                    } label: {
                        Label("AIで編集", systemImage: "sparkles")
                    }
                    .disabled(presentation.slides.isEmpty)

                    Divider()

                    // フェーズ2 機能
                    Button {
                        showDrawingEditor = true
                    } label: {
                        Label("描画・手書き", systemImage: "pencil.tip.crop.circle.badge.plus")
                    }
                    .disabled(presentation.slides.isEmpty)

                    Button {
                        showSpeakerCoach = true
                    } label: {
                        Label("スピーカーコーチ", systemImage: "waveform.badge.mic")
                    }

                    Button {
                        showCollaboration = true
                    } label: {
                        Label("共同編集", systemImage: "person.2.fill")
                    }

                    if displayManager.isExternalDisplayConnected {
                        Button {
                            showPresenterView = true
                        } label: {
                            Label("発表者ビュー (AirPlay)", systemImage: "airplayvideo")
                        }
                        .disabled(presentation.slides.isEmpty)
                    }

                    Divider()

                    // フェーズ3 機能
                    Button {
                        showDesignScore = true
                    } label: {
                        Label("AIデザインスコア", systemImage: "chart.bar.xaxis")
                    }
                    .disabled(presentation.slides.isEmpty)

                    Button {
                        showRehearsal = true
                    } label: {
                        Label("リハーサル録画", systemImage: "record.circle")
                    }

                    Divider()

                    Button {
                        showExportSheet = true
                    } label: {
                        Label("PDFで書き出し", systemImage: "arrow.down.doc")
                    }

                    Button {
                        showPPTXExport = true
                    } label: {
                        Label("PPTXで書き出し", systemImage: "doc.richtext")
                    }
                    .disabled(presentation.slides.isEmpty)

                    Button {
                        showQRShare = true
                    } label: {
                        Label("QRコードで共有", systemImage: "qrcode")
                    }

                    Button {
                        showExportSheet = true
                    } label: {
                        Label("画像で書き出し", systemImage: "photo")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(item: $editingSlide) { slide in
            SlideEditSheet(slide: slide) { updatedSlide in
                pushUndo()
                updateSlide(updatedSlide)
            }
        }
        .sheet(isPresented: $showExportSheet) {
            ExportView(presentation: presentation)
        }
        .sheet(isPresented: $showTemplateChange) {
            TemplateSelectorView(selectedTemplate: Binding(
                get: { presentation.template },
                set: { newTemplate in
                    pushUndo()
                    presentation.template = newTemplate
                    store.update(presentation)
                }
            ))
        }
        .fullScreenCover(isPresented: $showPresentation) {
            PresentationModeView(presentation: presentation)
        }
        .sheet(isPresented: $showAIEdit) {
            if !presentation.slides.isEmpty {
                AIEditView(slide: presentation.slides[currentSlideIndex]) { updatedSlide in
                    pushUndo()
                    updateSlide(updatedSlide)
                }
            }
        }
        .sheet(isPresented: $showColorSettings) {
            ColorSettingsView(
                customColors: Binding(
                    get: { presentation.customColors },
                    set: { newColors in
                        pushUndo()
                        presentation.customColors = newColors
                        store.update(presentation)
                    }
                ),
                template: presentation.template
            )
        }
        .onDisappear {
            store.update(presentation)
        }
        .sheet(item: $slideCopyTarget) { slide in
            SlidePickerView(
                sourcePresentation: presentation,
                slides: [slide],
                mode: .copy,
                onComplete: {}
            )
        }
        .sheet(item: $slideMoveTarget) { slide in
            SlidePickerView(
                sourcePresentation: presentation,
                slides: [slide],
                mode: .move,
                onComplete: {
                    // 移動後にプレゼンを再読み込み
                    if let updated = store.presentations.first(where: { $0.id == presentation.id }) {
                        presentation = updated
                        clampSlideIndex()
                    }
                }
            )
        }
        // フェーズ2: 描画エディタ
        .sheet(isPresented: $showDrawingEditor) {
            if !presentation.slides.isEmpty {
                SlideDrawingView(
                    slide: presentation.slides[currentSlideIndex],
                    presentation: presentation
                ) { drawingData in
                    pushUndo()
                    var updatedSlide = presentation.slides[currentSlideIndex]
                    updatedSlide.drawingData = drawingData
                    updateSlide(updatedSlide)
                }
            }
        }
        // フェーズ2: スピーカーコーチ
        .sheet(isPresented: $showSpeakerCoach) {
            SpeakerCoachView(presentation: presentation)
        }
        // フェーズ2: 共同編集
        .sheet(isPresented: $showCollaboration) {
            CollaborationView(presentation: $presentation)
        }
        // フェーズ2: 発表者ビュー (AirPlay)
        .fullScreenCover(isPresented: $showPresenterView) {
            PresenterView(presentation: presentation)
        }
        // フェーズ3: AIデザインスコア
        .sheet(isPresented: $showDesignScore) {
            DesignScoreView(presentation: presentation)
        }
        // フェーズ3: PPTXエクスポート
        .sheet(isPresented: $showPPTXExport) {
            PPTXExportView(presentation: presentation)
        }
        // フェーズ3: QRコード共有
        .sheet(isPresented: $showQRShare) {
            QRShareView(presentation: presentation)
        }
        // フェーズ3: リハーサル録画
        .sheet(isPresented: $showRehearsal) {
            RehearsalRecordingView(presentation: presentation)
        }
    }

    private var slidePreview: some View {
        GeometryReader { geometry in
            if presentation.slides.isEmpty {
                emptySlideView
            } else {
                TabView(selection: $currentSlideIndex) {
                    ForEach(Array(presentation.slides.enumerated()), id: \.element.id) { index, slide in
                        SlidePreviewCard(slide: slide, presentation: presentation)
                            .tag(index)
                            .onTapGesture(count: 2) {
                                editingSlide = slide
                            }
                            .padding(.horizontal, 16)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
    }

    private var emptySlideView: some View {
        VStack(spacing: 16) {
            Image(systemName: "rectangle.badge.plus")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("スライドがありません")
                .font(.headline)
                .foregroundStyle(.secondary)
            Button("スライドを追加") {
                addNewSlide()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Navigation Bar (Liquid Glass)

    private var slideNavigationBar: some View {
        HStack {
            Button {
                withAnimation { showSlideList.toggle() }
            } label: {
                Image(systemName: showSlideList ? "rectangle.grid.1x2.fill" : "rectangle.grid.1x2")
                    .font(.title3)
            }

            Spacer()

            if !presentation.slides.isEmpty {
                HStack(spacing: 4) {
                    Button {
                        if currentSlideIndex > 0 {
                            withAnimation { currentSlideIndex -= 1 }
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .disabled(currentSlideIndex == 0)

                    Text("\(currentSlideIndex + 1) / \(presentation.slides.count)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .monospacedDigit()
                        .padding(.horizontal, 8)

                    Button {
                        if currentSlideIndex < presentation.slides.count - 1 {
                            withAnimation { currentSlideIndex += 1 }
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                    .disabled(currentSlideIndex >= presentation.slides.count - 1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glassEffect(.regular, in: .capsule)
            }

            Spacer()

            // Undo/Redo ショートカットボタン
            HStack(spacing: 12) {
                Button {
                    undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.subheadline)
                }
                .disabled(undoStack.isEmpty)

                Button {
                    redo()
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.subheadline)
                }
                .disabled(redoStack.isEmpty)
            }

            Button {
                if !presentation.slides.isEmpty {
                    editingSlide = presentation.slides[currentSlideIndex]
                }
            } label: {
                Image(systemName: "pencil.circle")
                    .font(.title3)
            }
            .disabled(presentation.slides.isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .glassEffect()
    }

    // MARK: - Thumbnail List (Liquid Glass)

    private var slideThumbnailList: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(presentation.slides.enumerated()), id: \.element.id) { index, slide in
                    thumbnailItem(index: index, slide: slide)
                }
            }
            .padding()
        }
        .frame(height: 100)
        .glassEffect()
    }

    @ViewBuilder
    private func thumbnailItem(index: Int, slide: Slide) -> some View {
        let borderColor: Color = index == currentSlideIndex ? Color.accentColor : Color.clear
        let labelColor: Color = index == currentSlideIndex ? Color.accentColor : Color.secondary

        VStack(spacing: 4) {
            SlidePreviewCard(slide: slide, presentation: presentation)
                .frame(width: 120, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(borderColor, lineWidth: 2)
                )
                .shadow(radius: 2)
                .draggable(slide.id.uuidString) {
                    SlidePreviewCard(slide: slide, presentation: presentation)
                        .frame(width: 120, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .opacity(0.8)
                }

            Text("\(index + 1)")
                .font(.caption2)
                .foregroundStyle(labelColor)
        }
        .onTapGesture {
            withAnimation { currentSlideIndex = index }
        }
        .dropDestination(for: String.self) { items, _ in
            guard let droppedID = items.first,
                  let fromIndex = presentation.slides.firstIndex(where: { $0.id.uuidString == droppedID }) else {
                return false
            }
            let toIndex = index
            if fromIndex != toIndex {
                pushUndo()
                withAnimation {
                    presentation.slides.move(
                        fromOffsets: IndexSet(integer: fromIndex),
                        toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
                    )
                    currentSlideIndex = toIndex
                }
                store.update(presentation)
            }
            return true
        }
        .contextMenu {
            Button(role: .destructive) {
                pushUndo()
                deleteSlide(at: index)
            } label: {
                Label("削除", systemImage: "trash")
            }

            Button {
                pushUndo()
                duplicateSlide(at: index)
            } label: {
                Label("複製", systemImage: "doc.on.doc")
            }

            if index > 0 {
                Button {
                    pushUndo()
                    moveSlide(from: index, to: index - 1)
                } label: {
                    Label("前に移動", systemImage: "arrow.left")
                }
            }

            if index < presentation.slides.count - 1 {
                Button {
                    pushUndo()
                    moveSlide(from: index, to: index + 1)
                } label: {
                    Label("後ろに移動", systemImage: "arrow.right")
                }
            }

            Divider()

            Button {
                slideCopyTarget = slide
            } label: {
                Label("他プレゼンにコピー", systemImage: "doc.on.doc.fill")
            }

            Button {
                slideMoveTarget = slide
            } label: {
                Label("他プレゼンに移動", systemImage: "arrow.right.doc.on.clipboard")
            }
        }
    }

    // MARK: - Actions

    private func addNewSlide() {
        pushUndo()
        let newSlide = Slide(layout: .titleAndBody, title: "新しいスライド")
        presentation.slides.append(newSlide)
        currentSlideIndex = presentation.slides.count - 1
        store.update(presentation)
    }

    private func deleteSlide(at index: Int) {
        presentation.slides.remove(at: index)
        if currentSlideIndex >= presentation.slides.count {
            currentSlideIndex = max(0, presentation.slides.count - 1)
        }
        store.update(presentation)
    }

    private func duplicateSlide(at index: Int) {
        var duplicate = presentation.slides[index]
        duplicate = Slide(
            layout: duplicate.layout,
            title: duplicate.title,
            bodyText: duplicate.bodyText,
            bulletPoints: duplicate.bulletPoints,
            notes: duplicate.notes,
            imageSystemName: duplicate.imageSystemName
        )
        presentation.slides.insert(duplicate, at: index + 1)
        currentSlideIndex = index + 1
        store.update(presentation)
    }

    private func updateSlide(_ updatedSlide: Slide) {
        guard let index = presentation.slides.firstIndex(where: { $0.id == updatedSlide.id }) else {
            return
        }
        presentation.slides[index] = updatedSlide
        store.update(presentation)
    }

    private func moveSlide(from source: Int, to destination: Int) {
        withAnimation {
            presentation.slides.move(
                fromOffsets: IndexSet(integer: source),
                toOffset: destination > source ? destination + 1 : destination
            )
            currentSlideIndex = destination
        }
        store.update(presentation)
    }

    // MARK: - Undo/Redo

    private func pushUndo() {
        undoStack.append(presentation)
        redoStack.removeAll()
        // 最大20件まで保持
        if undoStack.count > 20 {
            undoStack.removeFirst()
        }
    }

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(presentation)
        presentation = previous
        clampSlideIndex()
        store.update(presentation)
    }

    private func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(presentation)
        presentation = next
        clampSlideIndex()
        store.update(presentation)
    }

    private func clampSlideIndex() {
        if presentation.slides.isEmpty {
            currentSlideIndex = 0
        } else if currentSlideIndex >= presentation.slides.count {
            currentSlideIndex = presentation.slides.count - 1
        }
    }
}
