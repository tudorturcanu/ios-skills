import Foundation

final class CommentStore {
    private var comments: [Int: [Comment]] = [:]

    func comments(for photoID: Int) -> [Comment] {
        if let existing = comments[photoID] {
            return existing
        }
        let seeded = [
            Comment(author: "Mara", body: "The light here is lovely.", postedAt: Date(timeIntervalSince1970: 1_710_000_000)),
            Comment(author: "Jon", body: "Is this the north side?", postedAt: Date(timeIntervalSince1970: 1_710_050_000)),
            Comment(author: "Priya", body: "Saving this one.", postedAt: Date(timeIntervalSince1970: 1_710_090_000))
        ]
        comments[photoID] = seeded
        return seeded
    }

    func add(_ comment: Comment, to photoID: Int) {
        var list = comments(for: photoID)
        list.append(comment)
        comments[photoID] = list
    }
}
