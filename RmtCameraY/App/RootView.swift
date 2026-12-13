import SwiftUI

struct RootView: View {

    @StateObject private var store = SessionStore()

    var body: some View {
        Group {
            if store.phase == .connected {
                MainTabView()
            } else {
                ConnectView()
            }
        }
        .environmentObject(store)
        .task { await store.restore() }
        .alert(
            "出错了",
            isPresented: Binding(
                get: { store.errorText != nil },
                set: { if !$0 { store.errorText = nil } }
            )
        ) {
            Button("好", role: .cancel) { store.errorText = nil }
        } message: {
            Text(store.errorText ?? "")
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            LiveView()
                .tabItem { Label("取景", systemImage: "camera.viewfinder") }
            GalleryView()
                .tabItem { Label("相册", systemImage: "photo.on.rectangle") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
    }
}