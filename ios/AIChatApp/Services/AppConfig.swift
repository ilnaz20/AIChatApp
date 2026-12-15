import Foundation

final class AppConfig: ObservableObject {
    static let shared = AppConfig()
    
    private let defaults = UserDefaults.standard
    private let kAIURLKey = "ai_chat_server_url"
    
    @Published var serverURLString: String {
        didSet {
            var trimmed = serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") {
                trimmed = "https://" + trimmed
            }
            defaults.set(trimmed, forKey: kAIURLKey)
        }
    }
    
    var serverURL: URL {
        URL(string: serverURLString) ?? URL(string: "https://ai.iloveputinnnn.ru")!
    }
    
    private init() {
        self.serverURLString = defaults.string(forKey: kAIURLKey) ?? "https://ai.iloveputinnnn.ru"
    }
}
