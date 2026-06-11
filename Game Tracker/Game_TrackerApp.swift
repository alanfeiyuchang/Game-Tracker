import SwiftUI

@main
struct Game_TrackerApp: App {
    @StateObject private var store = GameStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}

struct ContentView: View {
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            GamesView()
                .tabItem { Label("Games", systemImage: "die.face.5.fill") }
                .tag(0)
            ProfilesView()
                .tabItem { Label("Profiles", systemImage: "person.2.fill") }
                .tag(1)
        }
        .onAppear {
            if ProcessInfo.processInfo.environment["DEMO_TAB"] == "profiles" { tab = 1 }
        }
    }
}
