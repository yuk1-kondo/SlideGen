import SwiftUI
import Foundation

// MARK: - Codable Color Helper

struct CodableColor: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double

    var color: Color {
        Color(red: red, green: green, blue: blue).opacity(opacity)
    }

    init(red: Double, green: Double, blue: Double, opacity: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    init(color: Color) {
        let resolved = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.red = Double(r)
        self.green = Double(g)
        self.blue = Double(b)
        self.opacity = Double(a)
    }
}

// MARK: - Custom Color Scheme

struct CustomColorScheme: Codable, Equatable {
    var backgroundColor: CodableColor?
    var titleColor: CodableColor?
    var bodyColor: CodableColor?
    var accentColor: CodableColor?

    var isEmpty: Bool {
        backgroundColor == nil && titleColor == nil && bodyColor == nil && accentColor == nil
    }

    static let empty = CustomColorScheme()
}

// MARK: - Slide Transition

enum SlideTransition: String, Codable, CaseIterable, Identifiable {
    case none = "なし"
    case slide = "スライド"
    case fade = "フェード"
    case push = "プッシュ"
    case zoom = "ズーム"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .none: return "rectangle"
        case .slide: return "rectangle.lefthalf.inset.filled.arrow.left"
        case .fade: return "circle.lefthalf.filled"
        case .push: return "arrow.right.square"
        case .zoom: return "arrow.up.left.and.arrow.down.right"
        }
    }
}

// MARK: - Presentation

struct Presentation: Identifiable, Codable {
    let id: UUID
    var title: String
    var slides: [Slide]
    var template: SlideTemplate
    var customColors: CustomColorScheme
    var transition: SlideTransition
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "新しいプレゼンテーション",
        slides: [Slide] = [],
        template: SlideTemplate = .modern,
        customColors: CustomColorScheme = .empty,
        transition: SlideTransition = .slide,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.slides = slides
        self.template = template
        self.customColors = customColors
        self.transition = transition
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // 後方互換性のためカスタムデコーダーを用意
    enum CodingKeys: String, CodingKey {
        case id, title, slides, template, customColors, transition, createdAt, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        slides = try container.decode([Slide].self, forKey: .slides)
        template = try container.decode(SlideTemplate.self, forKey: .template)
        customColors = try container.decode(CustomColorScheme.self, forKey: .customColors)
        transition = try container.decodeIfPresent(SlideTransition.self, forKey: .transition) ?? .slide
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    /// テンプレートの色をカスタムカラーで上書きした実効色を返す
    var effectiveBackgroundColor: Color {
        customColors.backgroundColor?.color ?? template.backgroundColor
    }

    var effectiveTitleColor: Color {
        customColors.titleColor?.color ?? template.titleColor
    }

    var effectiveBodyColor: Color {
        customColors.bodyColor?.color ?? template.bodyColor
    }

    var effectiveAccentColor: Color {
        customColors.accentColor?.color ?? template.accentColor
    }
}

// MARK: - Slide

struct Slide: Identifiable, Codable, Equatable {
    let id: UUID
    var layout: SlideLayout
    var title: String
    var bodyText: String
    var bulletPoints: [String]
    var notes: String
    var imageSystemName: String?
    var imageData: Data?
    var drawingData: Data?

    init(
        id: UUID = UUID(),
        layout: SlideLayout = .titleAndBody,
        title: String = "",
        bodyText: String = "",
        bulletPoints: [String] = [],
        notes: String = "",
        imageSystemName: String? = nil,
        imageData: Data? = nil,
        drawingData: Data? = nil
    ) {
        self.id = id
        self.layout = layout
        self.title = title
        self.bodyText = bodyText
        self.bulletPoints = bulletPoints
        self.notes = notes
        self.imageSystemName = imageSystemName
        self.imageData = imageData
        self.drawingData = drawingData
    }

    // 後方互換性のためカスタムデコーダーを用意
    enum CodingKeys: String, CodingKey {
        case id, layout, title, bodyText, bulletPoints, notes, imageSystemName, imageData, drawingData
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        layout = try container.decode(SlideLayout.self, forKey: .layout)
        title = try container.decode(String.self, forKey: .title)
        bodyText = try container.decode(String.self, forKey: .bodyText)
        bulletPoints = try container.decode([String].self, forKey: .bulletPoints)
        notes = try container.decode(String.self, forKey: .notes)
        imageSystemName = try container.decodeIfPresent(String.self, forKey: .imageSystemName)
        imageData = try container.decodeIfPresent(Data.self, forKey: .imageData)
        drawingData = try container.decodeIfPresent(Data.self, forKey: .drawingData)
    }
}

// MARK: - Slide Layout

enum SlideLayout: String, Codable, CaseIterable {
    case titleOnly = "タイトルのみ"
    case titleAndBody = "タイトル＋本文"
    case titleAndBullets = "タイトル＋箇条書き"
    case titleAndImage = "タイトル＋画像"
    case blank = "白紙"

    var iconName: String {
        switch self {
        case .titleOnly: return "text.aligncenter"
        case .titleAndBody: return "doc.text"
        case .titleAndBullets: return "list.bullet"
        case .titleAndImage: return "photo"
        case .blank: return "rectangle"
        }
    }
}

// MARK: - Slide Template

enum SlideTemplate: String, Codable, CaseIterable, Identifiable {
    case modern = "モダン"
    case classic = "クラシック"
    case minimal = "ミニマル"
    case vibrant = "ビビッド"
    case dark = "ダーク"
    case nature = "ナチュラル"
    case tech = "テック"
    case education = "教育"

    var id: String { rawValue }

    var backgroundColor: Color {
        switch self {
        case .modern: return Color(red: 0.95, green: 0.95, blue: 0.97)
        case .classic: return .white
        case .minimal: return Color(red: 0.98, green: 0.98, blue: 0.98)
        case .vibrant: return Color(red: 0.2, green: 0.3, blue: 0.7)
        case .dark: return Color(red: 0.1, green: 0.1, blue: 0.12)
        case .nature: return Color(red: 0.94, green: 0.96, blue: 0.91)
        case .tech: return Color(red: 0.08, green: 0.1, blue: 0.18)
        case .education: return Color(red: 1.0, green: 0.98, blue: 0.94)
        }
    }

    var titleColor: Color {
        switch self {
        case .modern: return Color(red: 0.2, green: 0.2, blue: 0.3)
        case .classic: return .black
        case .minimal: return Color(red: 0.3, green: 0.3, blue: 0.3)
        case .vibrant: return .white
        case .dark: return .white
        case .nature: return Color(red: 0.2, green: 0.35, blue: 0.15)
        case .tech: return Color(red: 0.3, green: 0.9, blue: 0.95)
        case .education: return Color(red: 0.3, green: 0.25, blue: 0.15)
        }
    }

    var bodyColor: Color {
        switch self {
        case .modern: return Color(red: 0.4, green: 0.4, blue: 0.5)
        case .classic: return Color(red: 0.2, green: 0.2, blue: 0.2)
        case .minimal: return Color(red: 0.5, green: 0.5, blue: 0.5)
        case .vibrant: return Color(red: 0.9, green: 0.9, blue: 1.0)
        case .dark: return Color(red: 0.7, green: 0.7, blue: 0.75)
        case .nature: return Color(red: 0.35, green: 0.4, blue: 0.3)
        case .tech: return Color(red: 0.6, green: 0.7, blue: 0.75)
        case .education: return Color(red: 0.4, green: 0.35, blue: 0.25)
        }
    }

    var accentColor: Color {
        switch self {
        case .modern: return Color(red: 0.3, green: 0.5, blue: 0.9)
        case .classic: return Color(red: 0.7, green: 0.15, blue: 0.15)
        case .minimal: return Color(red: 0.2, green: 0.2, blue: 0.2)
        case .vibrant: return Color(red: 1.0, green: 0.6, blue: 0.2)
        case .dark: return Color(red: 0.4, green: 0.8, blue: 0.6)
        case .nature: return Color(red: 0.4, green: 0.7, blue: 0.3)
        case .tech: return Color(red: 0.0, green: 0.8, blue: 1.0)
        case .education: return Color(red: 0.85, green: 0.5, blue: 0.2)
        }
    }

    var previewDescription: String {
        switch self {
        case .modern: return "洗練されたブルー基調のデザイン"
        case .classic: return "フォーマルな白基調のデザイン"
        case .minimal: return "シンプルで余白を活かしたデザイン"
        case .vibrant: return "鮮やかなグラデーションのデザイン"
        case .dark: return "目に優しいダークモードデザイン"
        case .nature: return "自然をモチーフにした優しい配色"
        case .tech: return "サイバーな雰囲気のテクノロジー向け"
        case .education: return "温かみのある教育・研修向けデザイン"
        }
    }
}
