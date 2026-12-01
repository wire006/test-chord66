import Foundation

/// 設定を UserDefaults に保存し、次回起動時に復元する。
@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: TrainingSettings {
        didSet { save() }
    }

    private static let key = "trainingSettings.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(TrainingSettings.self, from: data) {
            settings = decoded
        } else {
            settings = TrainingSettings()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
