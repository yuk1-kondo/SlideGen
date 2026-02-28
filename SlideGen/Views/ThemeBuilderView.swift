import SwiftUI

struct ThemeBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var themeStore: ThemeStore
    @State private var editingTheme: CustomTheme
    @State private var isNew: Bool

    let onApply: ((CustomTheme) -> Void)?

    init(themeStore: ThemeStore, theme: CustomTheme? = nil, onApply: ((CustomTheme) -> Void)? = nil) {
        self.themeStore = themeStore
        self.onApply = onApply
        if let theme = theme {
            _editingTheme = State(initialValue: theme)
            _isNew = State(initialValue: false)
        } else {
            _editingTheme = State(initialValue: CustomTheme())
            _isNew = State(initialValue: true)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // テーマ名
                    nameSection

                    // プレビュー
                    previewSection

                    // 色の編集
                    colorsSection

                    // テンプレートから読み込み
                    templateImportSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(isNew ? "新しいテーマ" : "テーマ編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveTheme()
                        dismiss()
                    }
                }
            }
        }
    }

    // MARK: - Name

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("テーマ名")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            TextField("テーマ名を入力", text: $editingTheme.name)
                .textFieldStyle(.roundedBorder)
                .font(.body)
        }
    }

    // MARK: - Preview

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("プレビュー")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            previewCard
        }
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("サンプルタイトル")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundStyle(editingTheme.titleColor.color)

            Text("これはサンプルの本文テキストです。テーマの配色がどのように見えるか確認できます。")
                .font(.body)
                .foregroundStyle(editingTheme.bodyColor.color)

            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Text("項目\(i + 1)")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(editingTheme.accentColor.color.opacity(0.15))
                        .foregroundStyle(editingTheme.accentColor.color)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(editingTheme.backgroundColor.color, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.quaternary, lineWidth: 1))
    }

    // MARK: - Colors

    private var colorsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("配色")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            colorRow(title: "背景色", color: colorBinding(\.backgroundColor))
            colorRow(title: "タイトル色", color: colorBinding(\.titleColor))
            colorRow(title: "本文色", color: colorBinding(\.bodyColor))
            colorRow(title: "アクセント色", color: colorBinding(\.accentColor))
        }
    }

    private func colorRow(title: String, color: Binding<Color>) -> some View {
        HStack {
            Text(title)
                .font(.body)

            Spacer()

            ColorPicker("", selection: color, supportsOpacity: false)
                .labelsHidden()
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func colorBinding(_ keyPath: WritableKeyPath<CustomTheme, CodableColor>) -> Binding<Color> {
        Binding<Color>(
            get: { editingTheme[keyPath: keyPath].color },
            set: { editingTheme[keyPath: keyPath] = CodableColor(color: $0) }
        )
    }

    // MARK: - Template Import

    private var templateImportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("テンプレートから配色を読み込む")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 8) {
                ForEach(SlideTemplate.allCases) { template in
                    templateButton(template)
                }
            }
        }
    }

    private func templateButton(_ template: SlideTemplate) -> some View {
        Button {
            withAnimation {
                editingTheme.backgroundColor = CodableColor(color: template.backgroundColor)
                editingTheme.titleColor = CodableColor(color: template.titleColor)
                editingTheme.bodyColor = CodableColor(color: template.bodyColor)
                editingTheme.accentColor = CodableColor(color: template.accentColor)
            }
        } label: {
            VStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(template.backgroundColor)
                    .frame(height: 40)
                    .overlay(
                        Text("Aa")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(template.titleColor)
                    )
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary, lineWidth: 1))

                Text(template.rawValue)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Save

    private func saveTheme() {
        if isNew {
            themeStore.addTheme(editingTheme)
        } else {
            themeStore.updateTheme(editingTheme)
        }
        onApply?(editingTheme)
    }
}

// MARK: - Theme List View (テーマ管理画面)

struct ThemeListView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var themeStore: ThemeStore
    @State private var showBuilder = false
    @State private var editTarget: CustomTheme?

    let onSelect: ((CustomTheme) -> Void)?

    init(themeStore: ThemeStore, onSelect: ((CustomTheme) -> Void)? = nil) {
        self.themeStore = themeStore
        self.onSelect = onSelect
    }

    var body: some View {
        NavigationStack {
            Group {
                if themeStore.themes.isEmpty {
                    emptyState
                } else {
                    themeList
                }
            }
            .navigationTitle("マイテーマ")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editTarget = nil
                        showBuilder = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showBuilder) {
                if let target = editTarget {
                    ThemeBuilderView(themeStore: themeStore, theme: target)
                } else {
                    ThemeBuilderView(themeStore: themeStore)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "paintpalette")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("カスタムテーマはまだありません")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("＋ボタンで新しいテーマを作成しましょう")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
        }
    }

    private var themeList: some View {
        List {
            ForEach(themeStore.themes) { theme in
                themeRow(theme)
            }
            .onDelete { indexSet in
                for index in indexSet {
                    themeStore.deleteTheme(themeStore.themes[index])
                }
            }
        }
    }

    private func themeRow(_ theme: CustomTheme) -> some View {
        Button {
            onSelect?(theme)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                // カラーサンプル
                HStack(spacing: 2) {
                    Rectangle().fill(theme.backgroundColor.color)
                    Rectangle().fill(theme.titleColor.color)
                    Rectangle().fill(theme.bodyColor.color)
                    Rectangle().fill(theme.accentColor.color)
                }
                .frame(width: 48, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary, lineWidth: 1))

                VStack(alignment: .leading) {
                    Text(theme.name)
                        .font(.body)
                        .fontWeight(.medium)
                    Text(theme.createdAt, style: .date)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editTarget = theme
                showBuilder = true
            } label: {
                Label("編集", systemImage: "pencil")
            }
            Button {
                themeStore.duplicateTheme(theme)
            } label: {
                Label("複製", systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                themeStore.deleteTheme(theme)
            } label: {
                Label("削除", systemImage: "trash")
            }
        }
    }
}
