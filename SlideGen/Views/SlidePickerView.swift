import SwiftUI

/// スライドのコピー/移動先プレゼンテーションを選択するビュー
struct SlidePickerView: View {
    @EnvironmentObject var store: PresentationStore
    let sourcePresentation: Presentation
    let slides: [Slide]
    let mode: TransferMode
    let onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss

    enum TransferMode {
        case copy
        case move

        var title: String {
            switch self {
            case .copy: return "コピー先を選択"
            case .move: return "移動先を選択"
            }
        }

        var actionLabel: String {
            switch self {
            case .copy: return "コピー"
            case .move: return "移動"
            }
        }

        var iconName: String {
            switch self {
            case .copy: return "doc.on.doc"
            case .move: return "arrow.right.doc.on.clipboard"
            }
        }
    }

    /// 自分自身を除いた他のプレゼン一覧
    private var otherPresentations: [Presentation] {
        store.presentations.filter { $0.id != sourcePresentation.id }
    }

    var body: some View {
        NavigationStack {
            Group {
                if otherPresentations.isEmpty {
                    emptyState
                } else {
                    presentationList
                }
            }
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("他のプレゼンテーションがありません")
                .font(.headline)
                .foregroundStyle(.secondary)
            Text("先に新しいプレゼンテーションを作成してください")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
        }
        .padding()
    }

    // MARK: - List

    private var presentationList: some View {
        List {
            Section {
                slideInfo
            } header: {
                Text("\(mode.actionLabel)するスライド")
                    .fontWeight(.bold)
            }

            Section {
                ForEach(otherPresentations) { target in
                    targetRow(target)
                }
            } header: {
                Text("\(mode.actionLabel)先")
                    .fontWeight(.bold)
            }
        }
        .listStyle(.insetGrouped)
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    // MARK: - Slide Info

    private var slideInfo: some View {
        HStack(spacing: 12) {
            Image(systemName: mode.iconName)
                .font(.title3)
                .foregroundStyle(Color.accentColor)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(slides.count)枚のスライド")
                    .font(.headline)
                if let firstSlide = slides.first {
                    Text(firstSlide.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    // MARK: - Target Row

    private func targetRow(_ target: Presentation) -> some View {
        Button {
            executeTransfer(to: target)
        } label: {
            HStack(spacing: 16) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(target.effectiveBackgroundColor)
                    .frame(width: 48, height: 32)
                    .overlay(
                        VStack(spacing: 1) {
                            RoundedRectangle(cornerRadius: 1)
                                .fill(target.effectiveAccentColor)
                                .frame(width: 24, height: 2)
                            RoundedRectangle(cornerRadius: 0.5)
                                .fill(target.effectiveBodyColor.opacity(0.3))
                                .frame(width: 32, height: 1.5)
                        }
                    )
                    .shadow(color: .black.opacity(0.1), radius: 2, y: 1)

                VStack(alignment: .leading, spacing: 2) {
                    Text(target.title)
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text("\(target.slides.count)枚")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Execute

    private func executeTransfer(to target: Presentation) {
        switch mode {
        case .copy:
            store.copySlides(slides, to: target.id)
        case .move:
            store.moveSlides(slides, from: sourcePresentation.id, to: target.id)
        }
        onComplete()
        dismiss()
    }
}
