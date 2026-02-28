import SwiftUI
import PhotosUI

struct SlideEditSheet: View {
    @State var slide: Slide
    @Environment(\.dismiss) private var dismiss
    let onSave: (Slide) -> Void

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedImageData: Data?

    var body: some View {
        NavigationStack {
            Form {
                Section("レイアウト") {
                    Picker("レイアウト", selection: $slide.layout) {
                        ForEach(SlideLayout.allCases, id: \.self) { layout in
                            Label(layout.rawValue, systemImage: layout.iconName)
                                .tag(layout)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("タイトル") {
                    TextField("スライドタイトル", text: $slide.title)
                        .font(.headline)
                }

                if slide.layout == .titleAndBody || slide.layout == .titleAndImage || slide.layout == .titleOnly {
                    Section("本文") {
                        TextEditor(text: $slide.bodyText)
                            .frame(minHeight: 80)
                    }
                }

                if slide.layout == .titleAndBullets {
                    Section {
                        ForEach(slide.bulletPoints.indices, id: \.self) { index in
                            HStack {
                                Image(systemName: "circle.fill")
                                    .font(.system(size: 6))
                                    .foregroundStyle(.secondary)
                                TextField("項目", text: $slide.bulletPoints[index])
                            }
                        }
                        .onDelete { offsets in
                            slide.bulletPoints.remove(atOffsets: offsets)
                        }

                        Button {
                            slide.bulletPoints.append("")
                        } label: {
                            Label("項目を追加", systemImage: "plus")
                        }
                    } header: {
                        Text("箇条書き")
                    }
                }

                // 画像セクション
                Section("画像") {
                    if let imageData = slide.imageData,
                       let uiImage = UIImage(data: imageData) {
                        VStack {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 150)
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            Button(role: .destructive) {
                                slide.imageData = nil
                            } label: {
                                Label("画像を削除", systemImage: "trash")
                                    .font(.caption)
                            }
                            .buttonBorderShape(.capsule)
                        }
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label(
                            slide.imageData == nil ? "写真を追加" : "写真を変更",
                            systemImage: "photo.badge.plus"
                        )
                    }
                    .onChange(of: selectedPhotoItem) { _, newItem in
                        Task {
                            if let data = try? await newItem?.loadTransferable(type: Data.self) {
                                slide.imageData = data
                                if slide.layout != .titleAndImage {
                                    slide.layout = .titleAndImage
                                }
                            }
                        }
                    }
                }

                Section("発表者ノート") {
                    TextEditor(text: $slide.notes)
                        .frame(minHeight: 60)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("スライド編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(slide)
                        dismiss()
                    }
                    .tint(.accentColor)
                }
            }
        }
    }
}
