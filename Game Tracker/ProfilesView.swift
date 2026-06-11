import SwiftUI

struct ProfilesView: View {
    @EnvironmentObject var store: GameStore
    @State private var addingPerson = false

    var body: some View {
        NavigationStack {
            Group {
                if store.players.isEmpty {
                    ContentUnavailableView("No profiles yet", systemImage: "person.crop.circle.badge.plus",
                                           description: Text("Tap + to add a player."))
                } else {
                    List {
                        ForEach(store.players) { player in
                            NavigationLink {
                                PlayerProfileView(playerID: player.id)
                            } label: {
                                HStack(spacing: 12) {
                                    Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 40)
                                    VStack(alignment: .leading) {
                                        Text(player.name).font(.headline)
                                        Text("\(gamesPlayed(player.id)) games · \(wins(player.id)) wins")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .onDelete { idx in idx.map { store.players[$0] }.forEach(store.deletePlayer) }
                    }
                }
            }
            .navigationTitle("Profiles")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { addingPerson = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                }
            }
            .sheet(isPresented: $addingPerson) { PersonEditor(player: nil) }
        }
    }

    private func history(_ id: UUID) -> [ArchivedGame] {
        store.archivedGames.filter { $0.participantPlayerIDs.contains(id) }
    }
    private func gamesPlayed(_ id: UUID) -> Int { history(id).count }
    private func wins(_ id: UUID) -> Int {
        history(id).filter { a in a.entries.contains { $0.playerIDs.contains(id) && $0.isWinner } }.count
    }
}

struct PlayerProfileView: View {
    @EnvironmentObject var store: GameStore
    let playerID: UUID
    @State private var editing = false

    private var player: Player? { store.player(playerID) }

    private var history: [ArchivedGame] {
        store.archivedGames.filter { $0.participantPlayerIDs.contains(playerID) }
    }

    var body: some View {
        List {
            if let player {
                Section {
                    HStack(spacing: 16) {
                        Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 72)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(player.name).font(.title2.bold())
                            Text("\(history.count) games · \(winCount) wins")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Button { editing = true } label: { Label("Edit profile", systemImage: "pencil") }
                }
            }

            Section("Game history") {
                if history.isEmpty {
                    Text("No games recorded yet. Finish a game with “Start a new game” to log results here.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    ForEach(history) { a in
                        let entry = a.entries.first { $0.playerIDs.contains(playerID) }
                        HStack(spacing: 12) {
                            SymbolBadge(symbol: a.symbol, colorHex: a.colorHex, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.name).font(.subheadline.bold())
                                Text(a.date, style: .date).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let entry {
                                VStack(alignment: .trailing) {
                                    Text("\(entry.score) pts").font(.subheadline.bold().monospacedDigit())
                                    if entry.isWinner {
                                        Text("Won 🏆").font(.caption).foregroundStyle(Color(hex: "#27AE60"))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(player?.name ?? "Profile")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editing) {
            if let player { PersonEditor(player: player) }
        }
    }

    private var winCount: Int {
        history.filter { a in a.entries.contains { $0.playerIDs.contains(playerID) && $0.isWinner } }.count
    }
}
