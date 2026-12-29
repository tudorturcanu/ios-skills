import Foundation

final class ResponseCollector: NSObject, URLSessionDataDelegate {
    private var buffer = Data()
    var completion: ((String) -> Void)?

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffer.append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let text = String(decoding: buffer, as: UTF8.self)
        buffer.removeAll()
        completion?(text)
        completion = nil
    }
}

final class TagService {
    private let collector = ResponseCollector()
    private lazy var session = URLSession(configuration: .ephemeral,
                                          delegate: collector,
                                          delegateQueue: .main)

    func suggestions(for photo: Photo, completion: @escaping ([String]) -> Void) {
        let joined = photo.tags.joined(separator: ",")
        let encoded = joined.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        guard let url = URL(string: "data:text/plain,\(encoded)") else { return }
        collector.completion = { text in
            completion(text.split(separator: ",").map(String.init))
        }
        session.dataTask(with: url).resume()
    }

    deinit {
        session.finishTasksAndInvalidate()
    }
}
