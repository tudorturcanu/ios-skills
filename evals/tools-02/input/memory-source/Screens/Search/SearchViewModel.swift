import Foundation
import Combine

@MainActor
final class SearchViewModel {
    @Published var query = ""
    @Published private(set) var results: [Photo] = []
    @Published private(set) var summary = ""

    private let index: SearchIndex
    private var bag = Set<AnyCancellable>()

    init(index: SearchIndex) {
        self.index = index
        bind()
    }

    private func bind() {
        $query
            .removeDuplicates()
            .map { [index] text in index.matches(text) }
            .assign(to: \.results, on: self)
            .store(in: &bag)

        $results
            .map { $0.isEmpty ? "No matches" : "\($0.count) matches" }
            .assign(to: &$summary)
    }
}
