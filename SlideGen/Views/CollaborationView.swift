import SwiftUI

struct CollaborationView: View {
    @Binding var presentation: Presentation
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: PresentationStore
    @StateObject private var collab = CollaborationService()
    @State private var showReceivedAlert = false

    var body: some View {
        NavigationStack {
            List {
                // 接続ステータス
                statusSection

                // アクション
                actionSection

                // 接続中のピア
                if !collab.connectedPeers.isEmpty {
                    connectedSection
                }

                // 発見したピア
                if !collab.availablePeers.isEmpty {
                    availableSection
                }
            }
            .navigationTitle("共同編集")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        collab.stopSession()
                        dismiss()
                    }
                }
            }
            .alert("プレゼンテーションを受信", isPresented: $showReceivedAlert) {
                Button("取り込む") {
                    if let received = collab.receivedPresentation {
                        store.add(received)
                    }
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("受信したプレゼンテーションをライブラリに追加しますか？")
            }
            .onChange(of: collab.receivedPresentation) {
                if collab.receivedPresentation != nil {
                    showReceivedAlert = true
                }
            }
            .onChange(of: collab.receivedSlideUpdate) {
                if let update = collab.receivedSlideUpdate {
                    applySlideUpdate(update)
                }
            }
        }
    }

    // MARK: - Sections

    private var statusSection: some View {
        Section {
            HStack {
                Image(systemName: collab.connectedPeers.isEmpty ? "wifi.slash" : "wifi")
                    .foregroundStyle(collab.connectedPeers.isEmpty ? Color.secondary : Color.green)
                VStack(alignment: .leading, spacing: 4) {
                    Text(collab.connectedPeers.isEmpty ? "未接続" : "接続中")
                        .font(.headline)
                    Text(collab.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("ステータス")
        }
    }

    private var actionSection: some View {
        Section {
            // ホスティング
            Button {
                if collab.isHosting {
                    collab.stopHosting()
                } else {
                    collab.startHosting()
                }
            } label: {
                Label(
                    collab.isHosting ? "ホスティングを停止" : "ホストとして公開",
                    systemImage: collab.isHosting ? "antenna.radiowaves.left.and.right.slash" : "antenna.radiowaves.left.and.right"
                )
            }

            // ブラウジング
            Button {
                if collab.isBrowsing {
                    collab.stopBrowsing()
                } else {
                    collab.startBrowsing()
                }
            } label: {
                Label(
                    collab.isBrowsing ? "検索を停止" : "近くのデバイスを検索",
                    systemImage: collab.isBrowsing ? "magnifyingglass.circle.fill" : "magnifyingglass.circle"
                )
            }

            // プレゼン送信
            if !collab.connectedPeers.isEmpty {
                Button {
                    collab.sendPresentation(presentation)
                } label: {
                    Label("このプレゼンを送信", systemImage: "paperplane.fill")
                }
            }
        } header: {
            Text("アクション")
        }
    }

    private var connectedSection: some View {
        Section {
            ForEach(collab.connectedPeers, id: \.displayName) { peer in
                HStack {
                    Image(systemName: "person.circle.fill")
                        .foregroundStyle(.green)
                    Text(peer.displayName)
                    Spacer()
                    Text("接続中")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        } header: {
            Text("接続中のデバイス")
        }
    }

    private var availableSection: some View {
        Section {
            ForEach(collab.availablePeers, id: \.displayName) { peer in
                Button {
                    collab.invitePeer(peer)
                } label: {
                    HStack {
                        Image(systemName: "person.circle")
                            .foregroundStyle(.secondary)
                        Text(peer.displayName)
                        Spacer()
                        Text("タップして接続")
                            .font(.caption)
                            .foregroundStyle(.blue)
                    }
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("近くのデバイス")
        }
    }

    // MARK: - Helpers

    private func applySlideUpdate(_ update: SlideUpdateMessage) {
        guard update.index >= 0 && update.index < presentation.slides.count else { return }
        presentation.slides[update.index] = update.slide
    }
}
