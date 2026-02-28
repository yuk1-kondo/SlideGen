import Foundation
import SwiftUI

// MARK: - iCloud Sync Service
// NSUbiquitousKeyValueStore を使ったデバイス間同期
// 容量制限: 1MB / キー最大1024バイト → 各プレゼンを個別キーで保存

@MainActor
class iCloudSyncService: ObservableObject {
    static let shared = iCloudSyncService()

    @Published var isSyncing = false
    @Published var lastSyncDate: Date?
    @Published var syncError: String?
    @Published var isAvailable: Bool = false

    private let store = NSUbiquitousKeyValueStore.default
    private let listKey = "slidegen_presentation_ids"
    private let syncDateKey = "slidegen_last_sync"

    private init() {
        isAvailable = FileManager.default.ubiquityIdentityToken != nil
        setupNotifications()
    }

    private func setupNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(kvStoreDidChange(_:)),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store
        )
        store.synchronize()
    }

    @objc private func kvStoreDidChange(_ notification: Notification) {
        guard let info = notification.userInfo,
              let reason = info[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int else { return }
        // サーバー変更 or 最初の同期
        if reason == NSUbiquitousKeyValueStoreServerChange ||
           reason == NSUbiquitousKeyValueStoreInitialSyncChange {
            lastSyncDate = Date()
        }
    }

    // MARK: - Upload

    /// プレゼンテーション一覧をiCloudにアップロード
    func upload(presentations: [Presentation]) async {
        guard isAvailable else {
            syncError = "iCloudが利用できません。設定でサインインしてください。"
            return
        }
        isSyncing = true
        syncError = nil

        do {
            // IDリストを保存
            let ids = presentations.map { $0.id.uuidString }
            store.set(ids, forKey: listKey)

            // 各プレゼンを個別キーで保存
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            for presentation in presentations {
                let data = try encoder.encode(presentation)
                // KVSは容量制限があるため、大きすぎる場合はスキップ
                if data.count < 900_000 {
                    store.set(data, forKey: "slidegen_\(presentation.id.uuidString)")
                }
            }

            store.set(Date().timeIntervalSince1970, forKey: syncDateKey)
            store.synchronize()
            lastSyncDate = Date()
        } catch {
            syncError = "アップロード失敗: \(error.localizedDescription)"
        }

        isSyncing = false
    }

    // MARK: - Download

    /// iCloudからプレゼンテーションをダウンロード
    func download() async -> [Presentation] {
        guard isAvailable else {
            syncError = "iCloudが利用できません。"
            return []
        }
        isSyncing = true
        syncError = nil
        store.synchronize()

        var results: [Presentation] = []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let ids = store.array(forKey: listKey) as? [String] {
            for idString in ids {
                if let data = store.data(forKey: "slidegen_\(idString)"),
                   let presentation = try? decoder.decode(Presentation.self, from: data) {
                    results.append(presentation)
                }
            }
        }

        isSyncing = false
        if let ts = store.object(forKey: syncDateKey) as? Double {
            lastSyncDate = Date(timeIntervalSince1970: ts)
        }
        return results
    }
}
