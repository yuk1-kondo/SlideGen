import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: PresentationStore
    @EnvironmentObject var themeStore: ThemeStore
    @State private var showNewPresentation = false
    @State private var showMarkdownImport = false
    @State private var selectedPresentation: Presentation?
    @State private var showVoiceInput = false
    @State private var showThemeList = false
    // フェーズ3
    @State private var showWebImport = false
    @State private var showCameraImport = false

    var body: some View {
        NavigationStack {
            Group {
                if store.presentations.isEmpty {
                    emptyStateView
                } else {
                    presentationList
                }
            }
            .navigationTitle("SlideGen")
            .toolbarBackgroundVisibility(.automatic, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            showMarkdownImport = true
                        } label: {
                            Label("Markdownインポート", systemImage: "doc.text")
                        }

                        Button {
                            showWebImport = true
                        } label: {
                            Label("Webインポート", systemImage: "globe")
                        }

                        Button {
                            showCameraImport = true
                        } label: {
                            Label("カメラでスキャン", systemImage: "camera.viewfinder")
                        }

                        Button {
                            showVoiceInput = true
                        } label: {
                            Label("音声入力", systemImage: "mic.badge.plus")
                        }

                        Divider()

                        Button {
                            showThemeList = true
                        } label: {
                            Label("テーマ管理", systemImage: "paintpalette.fill")
                        }

                        // iCloud同期
                        Menu {
                            Button {
                                Task {
                                    await iCloudSyncService.shared.upload(presentations: store.presentations)
                                }
                            } label: {
                                Label("iCloudにアップロード", systemImage: "icloud.and.arrow.up")
                            }

                            Button {
                                Task {
                                    let downloaded = await iCloudSyncService.shared.download()
                                    for p in downloaded {
                                        if !store.presentations.contains(where: { $0.id == p.id }) {
                                            store.add(p)
                                        }
                                    }
                                }
                            } label: {
                                Label("iCloudからダウンロード", systemImage: "icloud.and.arrow.down")
                            }
                        } label: {
                            Label("iCloud同期", systemImage: "icloud")
                        }
                        .disabled(!iCloudSyncService.shared.isAvailable)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNewPresentation = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                    .tint(.accentColor)
                }
            }
            .sheet(isPresented: $showNewPresentation) {
                NewPresentationView()
            }
            .sheet(isPresented: $showMarkdownImport) {
                MarkdownImportView()
            }
            .sheet(isPresented: $showVoiceInput) {
                VoiceInputView()
            }
            .sheet(isPresented: $showThemeList) {
                ThemeListView(themeStore: themeStore)
            }
            .sheet(isPresented: $showWebImport) {
                WebImportView()
            }
            .sheet(isPresented: $showCameraImport) {
                CameraImportView()
            }
            .navigationDestination(item: $selectedPresentation) { presentation in
                SlideEditorView(presentation: presentation)
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                Text("プレゼンテーションがありません")
                    .font(.title3)
                    .fontWeight(.bold)

                Text("AIを使ってスライドを自動生成しましょう")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Button {
                showNewPresentation = true
            } label: {
                Label("新規作成", systemImage: "plus")
                    .font(.headline)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
        .padding()
    }

    // MARK: - List

    private var presentationList: some View {
        List {
            ForEach(store.presentations) { presentation in
                PresentationRow(presentation: presentation)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedPresentation = presentation
                    }
            }
            .onDelete(perform: store.delete)
        }
        .listStyle(.insetGrouped)
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}

// MARK: - Row

struct PresentationRow: View {
    let presentation: Presentation

    var body: some View {
        HStack(spacing: 16) {
            // サムネイル
            RoundedRectangle(cornerRadius: 8)
                .fill(presentation.effectiveBackgroundColor)
                .frame(width: 60, height: 40)
                .overlay(
                    VStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(presentation.effectiveAccentColor)
                            .frame(width: 30, height: 3)
                        RoundedRectangle(cornerRadius: 1)
                            .fill(presentation.effectiveBodyColor.opacity(0.3))
                            .frame(width: 40, height: 2)
                        RoundedRectangle(cornerRadius: 1)
                            .fill(presentation.effectiveBodyColor.opacity(0.3))
                            .frame(width: 35, height: 2)
                    }
                )
                .shadow(color: .black.opacity(0.1), radius: 2, y: 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(presentation.title)
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Label("\(presentation.slides.count)枚", systemImage: "rectangle.stack")
                    Text(presentation.template.rawValue)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text(presentation.updatedAt.formatted(.relative(presentation: .named)))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Presentation Hashable for NavigationDestination

extension Presentation: Hashable {
    static func == (lhs: Presentation, rhs: Presentation) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
