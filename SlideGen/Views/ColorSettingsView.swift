import SwiftUI

struct ColorSettingsView: View {
    @Binding var customColors: CustomColorScheme
    let template: SlideTemplate
    @Environment(\.dismiss) private var dismiss

    @State private var bgColor: Color
    @State private var ttlColor: Color
    @State private var bdColor: Color
    @State private var accColor: Color
    @State private var useCustomBg: Bool
    @State private var useCustomTitle: Bool
    @State private var useCustomBody: Bool
    @State private var useCustomAccent: Bool

    init(customColors: Binding<CustomColorScheme>, template: SlideTemplate) {
        _customColors = customColors
        self.template = template
        let colors = customColors.wrappedValue
        _bgColor = State(initialValue: colors.backgroundColor?.color ?? template.backgroundColor)
        _ttlColor = State(initialValue: colors.titleColor?.color ?? template.titleColor)
        _bdColor = State(initialValue: colors.bodyColor?.color ?? template.bodyColor)
        _accColor = State(initialValue: colors.accentColor?.color ?? template.accentColor)
        _useCustomBg = State(initialValue: colors.backgroundColor != nil)
        _useCustomTitle = State(initialValue: colors.titleColor != nil)
        _useCustomBody = State(initialValue: colors.bodyColor != nil)
        _useCustomAccent = State(initialValue: colors.accentColor != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                // プレビュー
                Section {
                    previewCard
                } header: {
                    Text("プレビュー")
                        .fontWeight(.bold)
                }

                // カラー設定
                Section {
                    colorRow(
                        label: "背景色",
                        isEnabled: $useCustomBg,
                        color: $bgColor,
                        defaultColor: template.backgroundColor
                    )
                    colorRow(
                        label: "タイトル色",
                        isEnabled: $useCustomTitle,
                        color: $ttlColor,
                        defaultColor: template.titleColor
                    )
                    colorRow(
                        label: "本文色",
                        isEnabled: $useCustomBody,
                        color: $bdColor,
                        defaultColor: template.bodyColor
                    )
                    colorRow(
                        label: "アクセント色",
                        isEnabled: $useCustomAccent,
                        color: $accColor,
                        defaultColor: template.accentColor
                    )
                } header: {
                    Text("カラー設定")
                        .fontWeight(.bold)
                } footer: {
                    Text("トグルをオフにするとテンプレートのデフォルト色に戻ります")
                }

                // リセット
                Section {
                    Button(role: .destructive) {
                        resetAll()
                    } label: {
                        Label("すべてリセット", systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .navigationTitle("カスタムカラー")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("適用") {
                        applyColors()
                        dismiss()
                    }
                    .tint(.accentColor)
                }
            }
        }
    }

    // MARK: - Preview Card

    private var previewCard: some View {
        let sampleSlide = Slide(
            layout: .titleAndBullets,
            title: "サンプルスライド",
            bodyText: "プレビュー用の本文テキストです",
            bulletPoints: ["ポイント1", "ポイント2", "ポイント3"]
        )

        return SlidePreviewCard(
            slide: sampleSlide,
            template: template,
            backgroundColor: useCustomBg ? bgColor : nil,
            titleColor: useCustomTitle ? ttlColor : nil,
            bodyColor: useCustomBody ? bdColor : nil,
            accentColor: useCustomAccent ? accColor : nil
        )
        .frame(height: 180)
        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
    }

    // MARK: - Color Row

    private func colorRow(
        label: String,
        isEnabled: Binding<Bool>,
        color: Binding<Color>,
        defaultColor: Color
    ) -> some View {
        HStack {
            Toggle(isOn: isEnabled) {
                Text(label)
            }

            if isEnabled.wrappedValue {
                ColorPicker("", selection: color, supportsOpacity: false)
                    .labelsHidden()
            } else {
                Circle()
                    .fill(defaultColor)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Circle().stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )
            }
        }
    }

    // MARK: - Actions

    private func applyColors() {
        customColors = CustomColorScheme(
            backgroundColor: useCustomBg ? CodableColor(color: bgColor) : nil,
            titleColor: useCustomTitle ? CodableColor(color: ttlColor) : nil,
            bodyColor: useCustomBody ? CodableColor(color: bdColor) : nil,
            accentColor: useCustomAccent ? CodableColor(color: accColor) : nil
        )
    }

    private func resetAll() {
        useCustomBg = false
        useCustomTitle = false
        useCustomBody = false
        useCustomAccent = false
        bgColor = template.backgroundColor
        ttlColor = template.titleColor
        bdColor = template.bodyColor
        accColor = template.accentColor
    }
}
