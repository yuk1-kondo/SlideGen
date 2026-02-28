import SwiftUI

struct TemplateSelectorView: View {
    @Binding var selectedTemplate: SlideTemplate
    @Environment(\.dismiss) private var dismiss

    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(SlideTemplate.allCases) { template in
                        TemplateCard(
                            template: template,
                            isSelected: selectedTemplate == template
                        )
                        .onTapGesture {
                            selectedTemplate = template
                            dismiss()
                        }
                    }
                }
                .padding()
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .navigationTitle("テンプレート")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

struct TemplateCard: View {
    let template: SlideTemplate
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 8) {
            // プレビュー
            RoundedRectangle(cornerRadius: 12)
                .fill(template.backgroundColor)
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay(
                    VStack(spacing: 6) {
                        Text("タイトル")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(template.titleColor)

                        VStack(spacing: 3) {
                            ForEach(0..<3, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 1)
                                    .fill(template.bodyColor.opacity(0.4))
                                    .frame(height: 3)
                            }
                        }
                        .padding(.horizontal, 20)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(template.accentColor)
                            .frame(width: 40, height: 4)
                    }
                    .padding()
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3)
                )
                .shadow(color: .black.opacity(0.1), radius: 4, y: 2)

            // ラベル
            VStack(spacing: 2) {
                Text(template.rawValue)
                    .font(.subheadline)
                    .fontWeight(.bold)
                Text(template.previewDescription)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
        )
    }
}
