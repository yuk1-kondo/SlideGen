import Foundation
import SwiftUI

/// ユーザーが作成したカスタムテーマ
struct CustomTheme: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var backgroundColor: CodableColor
    var titleColor: CodableColor
    var bodyColor: CodableColor
    var accentColor: CodableColor
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String = "マイテーマ",
        backgroundColor: CodableColor = CodableColor(red: 1.0, green: 1.0, blue: 1.0),
        titleColor: CodableColor = CodableColor(red: 0.1, green: 0.1, blue: 0.1),
        bodyColor: CodableColor = CodableColor(red: 0.3, green: 0.3, blue: 0.3),
        accentColor: CodableColor = CodableColor(red: 0.3, green: 0.5, blue: 0.9),
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.backgroundColor = backgroundColor
        self.titleColor = titleColor
        self.bodyColor = bodyColor
        self.accentColor = accentColor
        self.createdAt = createdAt
    }

    /// 既存のSlideTemplateからカスタムテーマを生成
    static func from(template: SlideTemplate) -> CustomTheme {
        CustomTheme(
            name: "\(template.rawValue) カスタム",
            backgroundColor: CodableColor(color: template.backgroundColor),
            titleColor: CodableColor(color: template.titleColor),
            bodyColor: CodableColor(color: template.bodyColor),
            accentColor: CodableColor(color: template.accentColor)
        )
    }

    /// CustomColorScheme に変換（プレゼンに適用するため）
    var asColorScheme: CustomColorScheme {
        CustomColorScheme(
            backgroundColor: backgroundColor,
            titleColor: titleColor,
            bodyColor: bodyColor,
            accentColor: accentColor
        )
    }
}

/// カスタムテーマの永続化と管理
@MainActor
class ThemeStore: ObservableObject {
    @Published var themes: [CustomTheme] = []

    private let storageKey = "SlideGen_CustomThemes"

    init() {
        load()
    }

    func addTheme(_ theme: CustomTheme) {
        themes.insert(theme, at: 0)
        save()
    }

    func updateTheme(_ theme: CustomTheme) {
        if let index = themes.firstIndex(where: { $0.id == theme.id }) {
            themes[index] = theme
            save()
        }
    }

    func deleteTheme(_ theme: CustomTheme) {
        themes.removeAll { $0.id == theme.id }
        save()
    }

    func duplicateTheme(_ theme: CustomTheme) {
        var copy = theme
        let newId = UUID()
        copy = CustomTheme(
            id: newId,
            name: "\(theme.name) コピー",
            backgroundColor: theme.backgroundColor,
            titleColor: theme.titleColor,
            bodyColor: theme.bodyColor,
            accentColor: theme.accentColor
        )
        themes.insert(copy, at: 0)
        save()
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(themes) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([CustomTheme].self, from: data) else { return }
        themes = decoded
    }
}
