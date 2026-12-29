import Foundation

@MainActor
final class CommentsViewModel {
    var onChange: (() -> Void)?

    private let photo: Photo
    private let store: CommentStore
    private(set) var comments: [Comment] = []

    init(photo: Photo, store: CommentStore) {
        self.photo = photo
        self.store = store
    }

    var title: String {
        "\(photo.title) (\(comments.count))"
    }

    func load() {
        comments = store.comments(for: photo.id)
        onChange?()
    }

    func post(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.add(Comment(author: "Me", body: trimmed, postedAt: Date()), to: photo.id)
        load()
    }
}
