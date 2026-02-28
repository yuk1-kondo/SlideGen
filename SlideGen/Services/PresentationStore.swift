import Foundation

@MainActor
class PresentationStore: ObservableObject {
    @Published var presentations: [Presentation] = []

    private let saveKey = "savedPresentations"

    init() {
        load()
    }

    // MARK: - CRUD

    func create(title: String, template: SlideTemplate) -> Presentation {
        let presentation = Presentation(title: title, template: template)
        presentations.insert(presentation, at: 0)
        save()
        return presentation
    }

    func update(_ presentation: Presentation) {
        guard let index = presentations.firstIndex(where: { $0.id == presentation.id }) else {
            return
        }
        var updated = presentation
        updated.updatedAt = Date()
        presentations[index] = updated
        save()
    }

    func add(_ presentation: Presentation) {
        presentations.insert(presentation, at: 0)
        save()
    }

    func delete(_ presentation: Presentation) {
        presentations.removeAll { $0.id == presentation.id }
        save()
    }

    func delete(at offsets: IndexSet) {
        presentations.remove(atOffsets: offsets)
        save()
    }

    // MARK: - Slide Copy & Move

    /// スライドを別のプレゼンテーションにコピーする
    func copySlides(_ slides: [Slide], to targetID: UUID) {
        guard let index = presentations.firstIndex(where: { $0.id == targetID }) else { return }
        let copiedSlides = slides.map { slide in
            Slide(
                layout: slide.layout,
                title: slide.title,
                bodyText: slide.bodyText,
                bulletPoints: slide.bulletPoints,
                notes: slide.notes,
                imageSystemName: slide.imageSystemName,
                imageData: slide.imageData
            )
        }
        presentations[index].slides.append(contentsOf: copiedSlides)
        presentations[index].updatedAt = Date()
        save()
    }

    /// スライドを現在のプレゼンから削除して別のプレゼンに移動する
    func moveSlides(_ slides: [Slide], from sourceID: UUID, to targetID: UUID) {
        let slideIDs = Set(slides.map { $0.id })
        copySlides(slides, to: targetID)
        guard let sourceIndex = presentations.firstIndex(where: { $0.id == sourceID }) else { return }
        presentations[sourceIndex].slides.removeAll { slideIDs.contains($0.id) }
        presentations[sourceIndex].updatedAt = Date()
        save()
    }

    /// Markdownテキストからプレゼンテーションを作成する
    func createFromSlides(title: String, template: SlideTemplate, slides: [Slide]) -> Presentation {
        let presentation = Presentation(title: title, slides: slides, template: template)
        presentations.insert(presentation, at: 0)
        save()
        return presentation
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(presentations) else { return }
        UserDefaults.standard.set(data, forKey: saveKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let decoded = try? JSONDecoder().decode([Presentation].self, from: data) else {
            return
        }
        presentations = decoded
    }
}
