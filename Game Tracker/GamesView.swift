import SwiftUI

struct GamesView: View {
    @EnvironmentObject var store: GameStore
    @State private var showingAdd = false
    @State private var showingDemoPerson = false
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if store.games.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationDestination(for: UUID.self) { id in
                GameDetailView(gameID: id)
            }
            .navigationTitle("Games")
            .onAppear {
                if ProcessInfo.processInfo.environment["DEMO_OPEN_FIRST"] == "1",
                   path.isEmpty, let g = store.games.first {
                    path = [g.id]
                }
                if ProcessInfo.processInfo.environment["DEMO_NEW_PERSON"] == "1" {
                    showingDemoPerson = true
                }
            }
            .sheet(isPresented: $showingDemoPerson) {
                PersonEditor(player: nil)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddGameSheet()
            }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                ForEach(store.games) { game in
                    Button {
                        path.append(game.id)
                    } label: {
                        GameCard(game: game)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "die.face.5")
                .font(.system(size: 54))
                .foregroundStyle(.secondary)
            Text("No games yet")
                .font(.title3.bold())
            Text("Tap + to start tracking points for a game.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

struct GameCard: View {
    @EnvironmentObject var store: GameStore
    let game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SymbolBadge(symbol: game.symbol, colorHex: game.colorHex, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.name).font(.headline)
                    Text("\(game.scores.count) \(game.teamsEnabled ? "teams" : "players")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.bold())
                    .foregroundStyle(.tertiary)
            }

            if let id = game.rankedSubjectIDs.first {
                let leader = store.subject(id, in: game)
                let isOver = game.winnerID != nil
                HStack(spacing: 8) {
                    Image(systemName: isOver ? "trophy.fill" : "chart.bar.fill")
                        .font(.caption)
                        .foregroundStyle(Color(hex: leader.colorHex))
                    Text("\(isOver ? "Winner" : "Leading"): \(leader.name)")
                        .font(.subheadline)
                    Spacer()
                    Text("\(game.total(for: id)) pts")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color(hex: leader.colorHex))
                }
                .padding(.top, 2)
            }
        }
        .cardStyle()
    }
}

// MARK: - Add game

struct AddGameSheet: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var symbol = "die.face.5.fill"
    @State private var colorHex = "#7B5EA7"
    @State private var presetID = "custom"
    @State private var selected: Set<UUID> = []
    @State private var addingPerson = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Game type") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(GamePreset.all) { preset in
                                Button { applyPreset(preset) } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: preset.symbol)
                                            .font(.system(size: 22))
                                            .foregroundStyle(presetID == preset.id ? .white : Color(hex: preset.colorHex))
                                            .frame(width: 52, height: 52)
                                            .background(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .fill(presetID == preset.id ? Color(hex: preset.colorHex) : Color(hex: preset.colorHex).opacity(0.16))
                                            )
                                        Text(preset.name).font(.caption2).foregroundStyle(.primary)
                                            .frame(width: 64).lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    if let p = GamePreset.all.first(where: { $0.id == presetID }), p.id != "custom" {
                        Text(p.blurb).font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("Game") {
                    TextField("Game name (e.g. Catan)", text: $name)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Palette.gameSymbols, id: \.self) { s in
                                Image(systemName: s)
                                    .font(.system(size: 22))
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(symbol == s ? Color.white : Color.primary)
                                    .background(
                                        Circle().fill(symbol == s ? Color(hex: colorHex) : Color(uiColor: .tertiarySystemFill))
                                    )
                                    .onTapGesture { symbol = s }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    ColorRow(selection: $colorHex)
                }

                if !store.groups.isEmpty {
                    Section("Quick add a group") {
                        ForEach(store.groups) { group in
                            Button {
                                selected.formUnion(group.memberIDs)
                            } label: {
                                HStack {
                                    Image(systemName: group.symbol)
                                    Text(group.name)
                                    Spacer()
                                    Text("\(group.memberIDs.count)")
                                        .foregroundStyle(.secondary)
                                    Image(systemName: "plus.circle")
                                }
                            }
                            .tint(.primary)
                        }
                    }
                }

                Section("Players") {
                    ForEach(store.players) { player in
                        Button {
                            toggle(player.id)
                        } label: {
                            HStack(spacing: 12) {
                                Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 32)
                                Text(player.name)
                                Spacer()
                                Image(systemName: selected.contains(player.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected.contains(player.id) ? Color.accentColor : Color.secondary)
                            }
                        }
                        .tint(.primary)
                    }
                    Button {
                        addingPerson = true
                    } label: {
                        Label("New Person", systemImage: "person.crop.circle.badge.plus")
                    }
                }
            }
            .navigationTitle("New Game")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        var template = Game(name: name, symbol: symbol, colorHex: colorHex)
                        if let p = GamePreset.all.first(where: { $0.id == presetID }) { p.apply(&template) }
                        store.createGame(template: template, participantIDs: Array(selected))
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
            }
            .sheet(isPresented: $addingPerson) {
                PersonEditor(player: nil) { newID in
                    selected.insert(newID)   // auto-select the person just created
                }
            }
        }
    }

    private func applyPreset(_ preset: GamePreset) {
        presetID = preset.id
        symbol = preset.symbol
        colorHex = preset.colorHex
        if name.isEmpty && preset.id != "custom" { name = preset.name }
    }

    private func toggle(_ id: UUID) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }
}
