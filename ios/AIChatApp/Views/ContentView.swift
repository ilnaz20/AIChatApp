import SwiftUI

struct ContentView: View {
    @ObservedObject var config = AppConfig.shared
    @State private var isLoading: Bool = false
    @State private var canGoBack: Bool = false
    @State private var canGoForward: Bool = false
    @State private var reloadTrigger: Bool = false
    @State private var isSettingsPresented: Bool = false
    
    var body: some View {
        ZStack(alignment: .top) {
            WebView(
                url: config.serverURL,
                isLoading: $isLoading,
                canGoBack: $canGoBack,
                canGoForward: $canGoForward,
                reloadTrigger: reloadTrigger
            )
            .ignoresSafeArea(.keyboard, edges: .bottom)
            
            // Top Loading Bar
            if isLoading {
                ProgressView()
                    .progressViewStyle(LinearProgressViewStyle(tint: .purple))
                    .frame(height: 2)
                    .padding(.top, 48)
            }
        }
        .overlay(alignment: .topTrailing) {
            // Minimal floating quick controls in top right corner
            HStack(spacing: 8) {
                Button {
                    reloadTrigger.toggle()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.primary)
                        .padding(7)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
                
                Button {
                    isSettingsPresented = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.primary)
                        .padding(7)
                        .background(.ultraThinMaterial)
                        .clipShape(Circle())
                }
            }
            .padding(.trailing, 12)
            .padding(.top, 48)
        }
        .sheet(isPresented: $isSettingsPresented) {
            SettingsSheetView()
        }
    }
}
