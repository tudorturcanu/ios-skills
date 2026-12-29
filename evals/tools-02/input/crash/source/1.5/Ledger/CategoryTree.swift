import Foundation

struct CategoryTree {
    let store: LedgerStore
    private let lookup: [Int: Category]

    init(store: LedgerStore) {
        self.store = store
        lookup = Dictionary(store.categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func roots() -> [Category] {
        children(of: nil)
    }

    func label(for category: Category) -> String {
        let count = store.count(inCategory: category.id)
        return count == 0 ? category.name : "\(category.name) (\(count))"
    }

    func path(for category: Category) -> String {
        let name = category.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parentID = category.parentID, let parent = lookup[parentID] else {
            return name
        }
        return path(for: parent) + " / " + name
    }

    func children(of parentID: Int?) -> [Category] {
        store.categories
            .filter { $0.parentID == parentID }
            .sorted { $0.name < $1.name }
    }

    func sortedByPath() -> [(Category, String)] {
        store.categories
            .map { ($0, path(for: $0)) }
            .sorted { $0.1 < $1.1 }
    }
}
