import SwiftUI

// MARK: - Per-game settings (opened from the gear on a game)

struct GameSettingsSheet: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID
    var onDelete: () -> Void

    @State private var addingPerson = false
    @State private var addingExisting = false
    @State private var savingGroup = false
    @State private var editingTeam: Team?
    @State private var addingTeam = false
    @State private var addingPlayGroup = false
    @State private var newStep = ""

    private var game: Game? { store.games.first { $0.id == gameID } }

    var body: some View {
        NavigationStack {
            if let game, let g = store.gameBinding(gameID) {
                Form {
                    gameSection(game, g)
                    rosterSection(game)
                    if !game.teamsEnabled { pointGroupsSection(game) }
                    winConditionSection(game, g)
                    behaviorSection(game, g)
                    scoringSection(game, g)
                    timerSection(game, g)
                    historySection(game)
                    dangerSection(game)
                }
                .navigationTitle("Game Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
                .sheet(isPresented: $addingPerson) {
                    PersonEditor(player: nil) { newID in
                        store.addParticipants([newID], to: gameID)
                    }
                }
                .sheet(isPresented: $addingExisting) {
                    AddPlayersToGameSheet(gameID: gameID)
                }
                .sheet(isPresented: $savingGroup) {
                    GroupEditor(preselected: Set(game.subjectIDs))
                }
                .sheet(isPresented: $addingTeam) {
                    TeamEditor(gameID: gameID, team: nil)
                }
                .sheet(item: $editingTeam) { t in
                    TeamEditor(gameID: gameID, team: t)
                }
                .sheet(isPresented: $addingPlayGroup) {
                    PlayGroupEditor(gameID: gameID)
                }
            } else {
                Text("Game not found").foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Game

    private func gameSection(_ game: Game, _ g: Binding<Game>) -> some View {
        Section("Game") {
            TextField("Name", text: g.name)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Palette.gameSymbols, id: \.self) { s in
                        Image(systemName: s)
                            .font(.system(size: 20))
                            .frame(width: 42, height: 42)
                            .foregroundStyle(game.symbol == s ? Color.white : Color.primary)
                            .background(Circle().fill(game.symbol == s ? Color(hex: game.colorHex) : Color(uiColor: .tertiarySystemFill)))
                            .onTapGesture { g.wrappedValue.symbol = s }
                    }
                }
                .padding(.vertical, 4)
            }
            ColorRow(selection: g.colorHex)
        }
    }

    // MARK: Roster (players or teams)

    @ViewBuilder
    private func rosterSection(_ game: Game) -> some View {
        if game.teamsEnabled {
            Section {
                ForEach(game.teams) { team in
                    Button { editingTeam = team } label: {
                        HStack(spacing: 12) {
                            SymbolBadge(symbol: "person.2.fill", colorHex: team.colorHex, size: 30)
                            VStack(alignment: .leading) {
                                Text(team.name).foregroundStyle(.primary)
                                Text(team.memberIDs.compactMap { store.player($0)?.name }.joined(separator: ", "))
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "pencil").foregroundStyle(.secondary)
                        }
                    }
                    .tint(.primary)
                }
                Button { addingTeam = true } label: {
                    Label("Add team", systemImage: "plus.circle")
                }
            } header: {
                Text("Teams")
            } footer: {
                Text("Tap a team to rename it, recolor it, or change members.")
            }
        } else {
            Section {
                ForEach(game.scores) { entry in
                    if let player = store.player(entry.subjectID) {
                        HStack(spacing: 12) {
                            Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 32)
                            Text(player.name)
                            Spacer()
                            Button { store.removeSubject(entry.subjectID, from: gameID) } label: {
                                Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Button { addingExisting = true } label: {
                    Label("Add existing people", systemImage: "person.2")
                }
                Button { addingPerson = true } label: {
                    Label("New person", systemImage: "person.crop.circle.badge.plus")
                }
                Button { savingGroup = true } label: {
                    Label("Save lineup as group", systemImage: "rectangle.stack.badge.person.crop")
                }
                .disabled(game.scores.isEmpty)
            } header: {
                Text("Players")
            } footer: {
                Text("New people are saved to your shared library and can be reused in other games.")
            }
        }
    }

    // MARK: Win condition

    private func winConditionSection(_ game: Game, _ g: Binding<Game>) -> some View {
        Section {
            Picker("Win condition", selection: g.winMode) {
                ForEach(WinMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            if game.winMode == .survival {
                Stepper(value: g.startValue, in: 0...1000, step: 1) {
                    labelRow("Start value", "\(game.startValue)")
                }
                Stepper(value: g.eliminationFloor, in: -100...100, step: 1) {
                    labelRow("Eliminated at", "\(game.eliminationFloor)")
                }
            } else {
                Toggle(game.winMode == .lowest ? "End at a limit" : "Set a win target", isOn: Binding(
                    get: { game.targetScore != nil },
                    set: { g.wrappedValue.targetScore = $0 ? (game.winMode == .lowest ? 100 : 50) : nil }
                ))
                if game.targetScore != nil {
                    Stepper(value: Binding(
                        get: { game.targetScore ?? 50 },
                        set: { g.wrappedValue.targetScore = $0 }
                    ), in: 1...1000, step: 5) {
                        labelRow(game.winMode == .lowest ? "Limit" : "Target", "\(game.targetScore ?? 50)")
                    }
                }
            }
            Toggle("Teams", isOn: Binding(
                get: { game.teamsEnabled },
                set: { store.setTeamsEnabled(gameID: gameID, $0) }
            ))
            Toggle("Round-by-round scoring", isOn: g.roundsEnabled)
        } header: {
            Text("How you win")
        } footer: {
            Text(footerText(game))
        }
    }

    private func labelRow(_ title: String, _ value: String) -> some View {
        HStack { Text(title); Spacer(); Text(value).foregroundStyle(.secondary) }
    }

    private func footerText(_ game: Game) -> String {
        switch game.winMode {
        case .highest: return "Most points wins" + (game.targetScore != nil ? " — first to \(game.targetScore!)." : ".")
        case .lowest:  return "Fewest points wins" + (game.targetScore != nil ? " — ends when someone reaches \(game.targetScore!)." : ".")
        case .survival: return "Everyone starts at \(game.startValue); you're out at \(game.eliminationFloor). Last one standing wins."
        }
    }

    // MARK: Scoring

    private func scoringSection(_ game: Game, _ g: Binding<Game>) -> some View {
        Section {
            ForEach(game.pointSteps, id: \.self) { value in
                HStack {
                    Image(systemName: "plusminus.circle").foregroundStyle(Color(hex: game.colorHex))
                    Text("\(value) points")
                }
            }
            .onDelete { idx in g.wrappedValue.pointSteps.remove(atOffsets: idx) }
            HStack {
                TextField("Add amount (e.g. 2)", text: $newStep)
                    .keyboardType(.numberPad)
                Button("Add") {
                    if let n = Int(newStep), n > 0, !game.pointSteps.contains(n) {
                        g.wrappedValue.pointSteps.append(n)
                        g.wrappedValue.pointSteps.sort()
                    }
                    newStep = ""
                }
                .disabled(Int(newStep) == nil)
            }
            Toggle("Allow negative scores", isOn: g.allowNegative)
        } header: {
            Text("Scoring")
        } footer: {
            Text("Point amounts become the tap buttons on the scoreboard.")
        }
    }

    // MARK: Timer

    private func timerSection(_ game: Game, _ g: Binding<Game>) -> some View {
        Section {
            Toggle("Enable timer", isOn: g.timerEnabled)
            if game.timerEnabled {
                Stepper(value: g.timerDuration, in: 10...3600, step: 10) {
                    HStack {
                        Text("Duration")
                        Spacer()
                        Text(String(format: "%d:%02d", game.timerDuration / 60, game.timerDuration % 60))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Timer")
        }
    }

    // MARK: Behavior (reorder animation + turn tracking)

    private func behaviorSection(_ game: Game, _ g: Binding<Game>) -> some View {
        Section {
            Toggle("Ranking reorder animation", isOn: g.reorderAnimationEnabled)
            Toggle("Turn tracking", isOn: g.turnEnabled)
            if game.turnEnabled && !game.teamsEnabled && !game.playGroups.isEmpty {
                Toggle("Track turns by group", isOn: g.turnByGroup)
            }
        } header: {
            Text("Display & turns")
        } footer: {
            Text("Reorder animation moves rows after the score changes. Turn tracking highlights whose turn it is and adds a “Next” button to the game.")
        }
    }

    // MARK: Point groups (solo mode)

    private func pointGroupsSection(_ game: Game) -> some View {
        Section {
            ForEach(game.playGroups) { grp in
                HStack(spacing: 12) {
                    SymbolBadge(symbol: "person.2.fill", colorHex: grp.colorHex, size: 30)
                    VStack(alignment: .leading) {
                        Text(grp.name).foregroundStyle(.primary)
                        Text(grp.memberIDs.compactMap { store.player($0)?.name }.joined(separator: ", "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button { store.ungroup(gameID: gameID, groupID: grp.id) } label: {
                        Text("Ungroup").font(.subheadline).foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button { addingPlayGroup = true } label: {
                Label("New group", systemImage: "person.2.badge.gearshape")
            }
            .disabled(game.scores.count < 2)
        } header: {
            Text("Point groups")
        } footer: {
            Text("Group players so one tap adds the same points to everyone in the group. Each player still keeps their own score.")
        }
    }

    // MARK: History

    private func historySection(_ game: Game) -> some View {
        Section {
            Button {
                store.archiveAndReset(gameID: gameID)
            } label: {
                Label("Start a new game", systemImage: "arrow.clockwise.circle.fill")
            }
            let past = store.archivedGames.filter { $0.originGameID == gameID }
            if past.isEmpty {
                Text("No past games yet. “Start a new game” saves the current result here and resets the board.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                ForEach(past) { a in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(a.winnerName.map { "🏆 \($0)" } ?? "Result")
                                .font(.subheadline.bold())
                            Spacer()
                            Text(a.date, style: .date).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(a.entries.map { "\($0.name) \($0.score)" }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
        } header: {
            Text("History")
        }
    }

    // MARK: Danger

    private func dangerSection(_ game: Game) -> some View {
        Section {
            Button(role: .destructive) {
                store.resetScores(gameID: gameID)
            } label: {
                Label("Reset all scores", systemImage: "arrow.counterclockwise")
            }
            Button(role: .destructive) {
                store.deleteGame(game)
                onDelete()
                dismiss()
            } label: {
                Label("Delete game", systemImage: "trash")
            }
        }
    }
}

// MARK: - Person editor (shared library)

struct PersonEditor: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let player: Player?
    var onCreate: ((UUID) -> Void)? = nil

    @State private var name = ""
    @State private var colorHex = "#7B5EA7"
    @State private var emoji: String? = nil
    @State private var pickingEmoji = false

    private var isEditing: Bool { player != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 10) {
                            Avatar(name: name.isEmpty ? "?" : name, colorHex: colorHex, emoji: emoji, size: 88)
                            Button {
                                pickingEmoji = true
                            } label: {
                                Label(emoji == nil ? "Add emoji" : "Change emoji", systemImage: "face.smiling")
                                    .font(.subheadline)
                            }
                        }
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                    TextField("Name", text: $name)
                }
                Section("Profile picture") {
                    Button {
                        pickingEmoji = true
                    } label: {
                        HStack {
                            Label("Choose emoji", systemImage: "face.smiling")
                            Spacer()
                            if let emoji {
                                Text(emoji).font(.title3)
                            } else {
                                Text("Initials").foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                    }
                    .tint(.primary)
                    if emoji != nil {
                        Button(role: .destructive) { emoji = nil } label: {
                            Label("Remove emoji (use initials)", systemImage: "xmark.circle")
                        }
                    }
                }
                Section("Color") {
                    ColorRow(selection: $colorHex)
                }
            }
            .navigationTitle(isEditing ? "Edit Person" : "New Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveAndClose() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .sheet(isPresented: $pickingEmoji) {
                EmojiPickerSheet(selection: $emoji)
            }
            .onAppear {
                if let player {
                    name = player.name
                    colorHex = player.colorHex
                    emoji = player.emoji
                } else {
                    colorHex = Palette.randomColor()
                }
                let env = ProcessInfo.processInfo.environment
                if let n = env["DEMO_PERSON_NAME"], name.isEmpty { name = n }
                if let e = env["DEMO_PERSON_EMOJI"], emoji == nil { emoji = e }
                if env["DEMO_OPEN_EMOJI"] == "1" { pickingEmoji = true }
            }
        }
    }

    private func saveAndClose() {
        if var player {
            player.name = name
            player.colorHex = colorHex
            player.emoji = emoji
            store.updatePlayer(player)
        } else if let id = store.addPlayer(name: name, colorHex: colorHex, emoji: emoji) {
            onCreate?(id)
        }
        dismiss()
    }
}

// MARK: - Group editor (shared library)

struct GroupEditor: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    var preselected: Set<UUID> = []

    @State private var name = ""
    @State private var symbol = "person.3.fill"
    @State private var selected: Set<UUID> = []
    @State private var didInit = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Group") {
                    TextField("Group name", text: $name)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Palette.groupSymbols, id: \.self) { s in
                                Image(systemName: s)
                                    .font(.system(size: 20))
                                    .frame(width: 40, height: 40)
                                    .foregroundStyle(symbol == s ? Color.white : Color.primary)
                                    .background(Circle().fill(symbol == s ? Color.accentColor : Color(uiColor: .tertiarySystemFill)))
                                    .onTapGesture { symbol = s }
                            }
                        }
                    }
                }
                Section("Members") {
                    ForEach(store.players) { player in
                        Button {
                            if selected.contains(player.id) { selected.remove(player.id) }
                            else { selected.insert(player.id) }
                        } label: {
                            HStack(spacing: 12) {
                                Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 32)
                                Text(player.name)
                                Spacer()
                                Image(systemName: selected.contains(player.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected.contains(player.id) ? Color.accentColor : .secondary)
                            }
                        }
                        .tint(.primary)
                    }
                }
            }
            .navigationTitle("New Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addGroup(name: name, memberIDs: Array(selected), symbol: symbol)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || selected.isEmpty)
                }
            }
            .onAppear {
                if !didInit { selected = preselected; didInit = true }
            }
        }
    }
}

// MARK: - Team editor (per-game)

struct TeamEditor: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID
    let team: Team?

    @State private var name = ""
    @State private var colorHex = "#2D9CDB"
    @State private var members: Set<UUID> = []
    @State private var didInit = false

    private var isEditing: Bool { team != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Team") {
                    TextField("Team name", text: $name)
                    ColorRow(selection: $colorHex)
                }
                Section("Members") {
                    ForEach(store.players) { player in
                        Button {
                            if members.contains(player.id) { members.remove(player.id) }
                            else { members.insert(player.id) }
                        } label: {
                            HStack(spacing: 12) {
                                Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 32)
                                Text(player.name)
                                Spacer()
                                Image(systemName: members.contains(player.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(members.contains(player.id) ? Color.accentColor : .secondary)
                            }
                        }
                        .tint(.primary)
                    }
                }
            }
            .navigationTitle(isEditing ? "Edit Team" : "New Team")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if var team {
                            team.name = name; team.colorHex = colorHex; team.memberIDs = Array(members)
                            store.updateTeam(gameID: gameID, team: team)
                        } else {
                            store.addTeam(gameID: gameID, name: name, colorHex: colorHex, memberIDs: Array(members))
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard !didInit else { return }
                if let team { name = team.name; colorHex = team.colorHex; members = Set(team.memberIDs) }
                didInit = true
            }
        }
    }
}

// MARK: - Point-group editor (in-game, solo mode)

struct PlayGroupEditor: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID

    @State private var name = ""
    @State private var colorHex = "#F2994A"
    @State private var members: Set<UUID> = []

    private var game: Game? { store.games.first { $0.id == gameID } }

    var body: some View {
        NavigationStack {
            Form {
                Section("Group") {
                    TextField("Group name (e.g. Blue Team)", text: $name)
                    ColorRow(selection: $colorHex)
                }
                Section("Members") {
                    if let game {
                        ForEach(game.subjectIDs, id: \.self) { sid in
                            if let player = store.player(sid) {
                                Button {
                                    if members.contains(sid) { members.remove(sid) } else { members.insert(sid) }
                                } label: {
                                    HStack(spacing: 12) {
                                        Avatar(name: player.name, colorHex: player.colorHex, emoji: player.emoji, size: 32)
                                        Text(player.name)
                                        Spacer()
                                        Image(systemName: members.contains(sid) ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(members.contains(sid) ? Color.accentColor : .secondary)
                                    }
                                }
                                .tint(.primary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("New Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addPlayGroup(gameID: gameID, name: name, colorHex: colorHex, memberIDs: Array(members))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || members.count < 2)
                }
            }
        }
    }
}
