import Foundation
import Combine

final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    @Published var slideshowInterval: TimeInterval = 2.5
    @Published var showsCaptions = true
    @Published var exportQuality: Double = 0.85

    private var bag = Set<AnyCancellable>()

    private init() {
        $exportQuality
            .dropFirst()
            .sink { value in
                UserDefaults.standard.set(value, forKey: "exportQuality")
            }
            .store(in: &bag)
    }

    func registerDefaults() {
        UserDefaults.standard.register(defaults: ["exportQuality": 0.85, "captions": true])
        showsCaptions = UserDefaults.standard.bool(forKey: "captions")
    }
}
