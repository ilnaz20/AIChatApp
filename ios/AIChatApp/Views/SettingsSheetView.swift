import SwiftUI
import WebKit

struct SettingsSheetView: View {
    @ObservedObject var config = AppConfig.shared
    @Environment(\.dismiss) private var dismiss
    @State private var urlInput: String = ""
    @State private var isCleared: Bool = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Адрес сервера ИИ"), footer: Text("По умолчанию используется ваш сервер Open WebUI https://ai.iloveputinnnn.ru")) {
                    TextField("https://...", text: $urlInput)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    
                    Button("Сохранить адрес") {
                        config.serverURLString = urlInput
                        dismiss()
                    }
                }
                
                Section(header: Text("Действия")) {
                    Button(role: .destructive) {
                        clearWebData()
                    } label: {
                        HStack {
                            Text("Очистить кэш и сессии")
                            Spacer()
                            if isCleared {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.green)
                            }
                        }
                    }
                }
                
                Section(header: Text("О приложении")) {
                    HStack {
                        Text("Клиент")
                        Spacer()
                        Text("AI Chat Assistant v1.0")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("Платформа")
                        Spacer()
                        Text("Open WebUI iOS Native")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                urlInput = config.serverURLString
            }
        }
    }
    
    private func clearWebData() {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.fetchDataRecords(ofTypes: types) { records in
            dataStore.removeData(ofTypes: types, for: records) {
                DispatchQueue.main.async {
                    self.isCleared = true
                }
            }
        }
    }
}
