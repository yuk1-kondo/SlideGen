import Foundation
import MultipeerConnectivity
import SwiftUI

/// Multipeer Connectivity を使った近距離共同編集サービス
@MainActor
class CollaborationService: NSObject, ObservableObject {
    @Published var connectedPeers: [MCPeerID] = []
    @Published var isHosting = false
    @Published var isBrowsing = false
    @Published var availablePeers: [MCPeerID] = []
    @Published var receivedPresentation: Presentation?
    @Published var statusMessage: String = ""
    @Published var receivedSlideUpdate: SlideUpdateMessage?

    private let serviceType = "slidegen-collab"
    private var peerID: MCPeerID
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?

    override init() {
        self.peerID = MCPeerID(displayName: UIDevice.current.name)
        super.init()
    }

    // MARK: - Session Management

    func startSession() {
        session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        session?.delegate = self
    }

    func stopSession() {
        stopHosting()
        stopBrowsing()
        session?.disconnect()
        session = nil
        connectedPeers = []
        availablePeers = []
    }

    // MARK: - Hosting (招待を受け入れる側)

    func startHosting() {
        startSession()
        advertiser = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: nil, serviceType: serviceType)
        advertiser?.delegate = self
        advertiser?.startAdvertisingPeer()
        isHosting = true
        statusMessage = "他のデバイスからの接続を待っています..."
    }

    func stopHosting() {
        advertiser?.stopAdvertisingPeer()
        advertiser = nil
        isHosting = false
    }

    // MARK: - Browsing (接続先を探す側)

    func startBrowsing() {
        startSession()
        browser = MCNearbyServiceBrowser(peer: peerID, serviceType: serviceType)
        browser?.delegate = self
        browser?.startBrowsingForPeers()
        isBrowsing = true
        statusMessage = "近くのデバイスを探しています..."
    }

    func stopBrowsing() {
        browser?.stopBrowsingForPeers()
        browser = nil
        isBrowsing = false
        availablePeers = []
    }

    func invitePeer(_ peer: MCPeerID) {
        guard let session = session else { return }
        browser?.invitePeer(peer, to: session, withContext: nil, timeout: 30)
        statusMessage = "\(peer.displayName) に接続中..."
    }

    // MARK: - Data Sending

    /// プレゼンテーション全体を送信
    func sendPresentation(_ presentation: Presentation) {
        guard let session = session, !session.connectedPeers.isEmpty else {
            statusMessage = "接続されたデバイスがありません"
            return
        }

        let message = CollaborationMessage(
            type: .fullSync,
            presentation: presentation,
            slideUpdate: nil
        )

        do {
            let data = try JSONEncoder().encode(message)
            try session.send(data, toPeers: session.connectedPeers, with: .reliable)
            statusMessage = "プレゼンテーションを送信しました"
        } catch {
            statusMessage = "送信エラー: \(error.localizedDescription)"
        }
    }

    /// 個別のスライド更新を送信
    func sendSlideUpdate(_ slide: Slide, at index: Int) {
        guard let session = session, !session.connectedPeers.isEmpty else { return }

        let update = SlideUpdateMessage(slide: slide, index: index)
        let message = CollaborationMessage(
            type: .slideUpdate,
            presentation: nil,
            slideUpdate: update
        )

        do {
            let data = try JSONEncoder().encode(message)
            try session.send(data, toPeers: session.connectedPeers, with: .reliable)
        } catch {
            // 送信エラーは静かに処理
        }
    }
}

// MARK: - Message Types

struct CollaborationMessage: Codable {
    enum MessageType: String, Codable {
        case fullSync
        case slideUpdate
    }

    let type: MessageType
    let presentation: Presentation?
    let slideUpdate: SlideUpdateMessage?
}

struct SlideUpdateMessage: Codable, Equatable {
    let slide: Slide
    let index: Int
}

// MARK: - MCSessionDelegate

extension CollaborationService: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        Task { @MainActor in
            connectedPeers = session.connectedPeers
            switch state {
            case .connected:
                statusMessage = "\(peerID.displayName) が接続しました"
            case .connecting:
                statusMessage = "\(peerID.displayName) に接続中..."
            case .notConnected:
                statusMessage = "\(peerID.displayName) が切断しました"
            @unknown default:
                break
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        Task { @MainActor in
            do {
                let message = try JSONDecoder().decode(CollaborationMessage.self, from: data)
                switch message.type {
                case .fullSync:
                    if let presentation = message.presentation {
                        receivedPresentation = presentation
                        statusMessage = "\(peerID.displayName) からプレゼンテーションを受信しました"
                    }
                case .slideUpdate:
                    if let update = message.slideUpdate {
                        receivedSlideUpdate = update
                    }
                }
            } catch {
                statusMessage = "受信データの解析に失敗しました"
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - MCNearbyServiceAdvertiserDelegate

extension CollaborationService: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        // 自動的に招待を受け入れ
        Task { @MainActor in
            invitationHandler(true, session)
            statusMessage = "\(peerID.displayName) からの招待を受け入れました"
        }
    }
}

// MARK: - MCNearbyServiceBrowserDelegate

extension CollaborationService: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        Task { @MainActor in
            if !availablePeers.contains(peerID) {
                availablePeers.append(peerID)
            }
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        Task { @MainActor in
            availablePeers.removeAll { $0 == peerID }
        }
    }
}
