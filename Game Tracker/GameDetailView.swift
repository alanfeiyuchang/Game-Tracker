import SwiftUI

struct GameDetailView: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID

    @State private var step: Int = 1
    @State private var showingSettings = false
    @State private var addingRound = false
    @State private var confirmNewGame = false
    @State private var order: [UUID] = []

    private var game: Game? { store.games.first { $0.id == gameID } }

    /// A value that changes whenever any total changes (drives the reorder).
    private func totalsKey(_ g: Game) -> String {
        g.subjectIDs.sorted { $0.uuidString < $1.uuidString }
            .map { "\($0.uuidString):\(g.total(for: $0))" }
            .joined(separator: "|")
    }

    /// Keep `order` but drop missing ids and append new ones (no repositioning).
    private func reconcileOrder(_ g: Game) {
        var newOrder = order.filter { g.subjectIDs.contains($0) }
        for id in g.rankedSubjectIDs where !newOrder.contains(id) { newOrder.append(id) }
        order = newOrder
    }

    private var displayOrder: [UUID] {
        guard let g = game else { return [] }
        let ids = order.filter { g.subjectIDs.contains($0) }
        return ids.isEmpty ? g.rankedSubjectIDs : ids
    }

    var body: some View {
        Group {
            if let game {
                content(game)
            } else {
                Text("Game not found").foregroundStyle(.secondary)
            }
        }
        .onAppear {
            if let g = game, !g.pointSteps.contains(step), let first = g.pointSteps.first {
                step = first
            }
            if ProcessInfo.processInfo.environment["DEMO_OPEN_SETTINGS"] == "1" { showingSettings = true }
            if ProcessInfo.processInfo.environment["DEMO_ADD_ROUND"] == "1" { addingRound = true }
        }
    }

    private func content(_ game: Game) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                header(game)
                leaderboard(game)
                if game.roundsEnabled {
                    roundsSection(game)
                }
                newGameButton(game)
            }
            .padding(16)
        }
        .confirmationDialog("Start a new game?", isPresented: $confirmNewGame, titleVisibility: .visible) {
            Button("Start new game", role: .destructive) { store.archiveAndReset(gameID: gameID) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This saves the current result to history and resets all scores.")
        }
        .onAppear {
            order = game.rankedSubjectIDs
            if game.turnEnabled && game.currentTurnID == nil {
                store.setCurrentTurn(gameID: gameID, turnOrder(game).first)
            }
        }
        .onChange(of: totalsKey(game)) { _, _ in
            if game.reorderAnimationEnabled {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    guard let g = self.game else { return }
                    self.order = g.rankedSubjectIDs
                }
            } else {
                reconcileOrder(game)
            }
        }
        .onChange(of: game.subjectIDs) { _, _ in reconcileOrder(game) }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingSettings = true } label: { Image(systemName: "gearshape.fill") }
            }
        }
        .sheet(isPresented: $showingSettings) {
            GameSettingsSheet(gameID: gameID, onDelete: { dismiss() })
        }
        .sheet(isPresented: $addingRound) {
            AddRoundSheet(gameID: gameID)
        }
    }

    @ViewBuilder
    private func header(_ game: Game) -> some View {
        if let wid = game.winnerID {
            WinnerBanner(subject: store.subject(wid, in: game))
        }
        if game.timerEnabled {
            TimerCard(duration: game.timerDuration)
        }
        if game.turnEnabled {
            turnBar(game)
        }
        if !game.roundsEnabled {
            stepPicker(game)
        }
        if !game.teamsEnabled && !game.roundsEnabled && !game.playGroups.isEmpty {
            groupsControl(game)
        }
    }

    private func groupsControl(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GROUPS  (+\(step) to everyone)")
                .font(.caption.bold()).foregroundStyle(.secondary)
            ForEach(game.playGroups) { grp in
                HStack(spacing: 12) {
                    SymbolBadge(symbol: "person.2.fill", colorHex: grp.colorHex, size: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(grp.name).font(.subheadline.bold())
                        Text(grp.memberIDs.compactMap { store.player($0)?.name }.joined(separator: ", "))
                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button { store.adjustGroup(gameID: gameID, groupID: grp.id, by: -step) } label: {
                        Image(systemName: "minus").font(.headline)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color(uiColor: .tertiarySystemFill)))
                    }.buttonStyle(.plain)
                    Button { store.adjustGroup(gameID: gameID, groupID: grp.id, by: step) } label: {
                        Image(systemName: "plus").font(.headline).foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(Color(hex: grp.colorHex)))
                    }.buttonStyle(.plain)
                }
            }
        }
        .cardStyle()
    }

    private func newGameButton(_ game: Game) -> some View {
        Button { confirmNewGame = true } label: {
            Label("Start new game", systemImage: "arrow.clockwise.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(hex: game.colorHex).opacity(0.15))
                )
                .foregroundStyle(Color(hex: game.colorHex))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    private func leaderboard(_ game: Game) -> some View {
        VStack(spacing: 12) {
            ForEach(displayOrder, id: \.self) { sid in
                SubjectRow(subject: store.subject(sid, in: game),
                           total: game.total(for: sid),
                           isWinner: game.winnerID == sid,
                           isEliminated: game.isEliminated(sid),
                           isCurrentTurn: isTurn(sid, game),
                           showButtons: !game.roundsEnabled,
                           onAdd: { store.adjust(gameID: gameID, subjectID: sid, by: step) },
                           onSubtract: { store.adjust(gameID: gameID, subjectID: sid, by: -step) })
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.82), value: order)
    }

    private func stepPicker(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("POINTS PER TAP")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ForEach(game.pointSteps, id: \.self) { value in
                    Button { step = value } label: {
                        Text("\(value)")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(step == value ? Color(hex: game.colorHex) : Color(uiColor: .secondarySystemGroupedBackground))
                            )
                            .foregroundStyle(step == value ? Color.white : Color.primary)
                    }
                }
            }
        }
    }

    // MARK: Turn tracking

    private func turnOrder(_ g: Game) -> [UUID] {
        if g.turnByGroup && !g.teamsEnabled {
            var ids: [UUID] = []
            for sid in g.subjectIDs {
                if let grp = g.group(of: sid) {
                    if !ids.contains(grp.id) { ids.append(grp.id) }
                } else {
                    ids.append(sid)
                }
            }
            return ids
        }
        return g.subjectIDs
    }

    private func isTurn(_ sid: UUID, _ g: Game) -> Bool {
        guard g.turnEnabled, let cur = g.currentTurnID else { return false }
        if g.turnByGroup && !g.teamsEnabled, let grp = g.group(of: sid) { return grp.id == cur }
        return sid == cur
    }

    private func turnName(_ g: Game) -> String {
        guard let cur = g.currentTurnID else { return "—" }
        if g.turnByGroup && !g.teamsEnabled, let grp = g.playGroups.first(where: { $0.id == cur }) { return grp.name }
        return store.subject(cur, in: g).name
    }

    private func advanceTurn(_ g: Game) {
        let order = turnOrder(g)
        guard !order.isEmpty else { return }
        let next: UUID
        if let cur = g.currentTurnID, let i = order.firstIndex(of: cur) {
            next = order[(i + 1) % order.count]
        } else {
            next = order[0]
        }
        store.setCurrentTurn(gameID: gameID, next)
    }

    private func turnBar(_ game: Game) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "figure.walk.circle.fill")
                .font(.title2)
                .foregroundStyle(Color(hex: game.colorHex))
            VStack(alignment: .leading, spacing: 0) {
                Text("CURRENT TURN").font(.caption2.bold()).foregroundStyle(.secondary)
                Text(turnName(game)).font(.headline)
            }
            Spacer()
            Button {
                advanceTurn(game)
            } label: {
                Label("Next", systemImage: "arrow.right")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Capsule().fill(Color(hex: game.colorHex)))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .cardStyle()
    }

    private func roundsSection(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ROUNDS (\(game.rounds.count))")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    addingRound = true
                } label: {
                    Label("Add round", systemImage: "plus.circle.fill")
                        .font(.subheadline.bold())
                }
            }
            if game.rounds.isEmpty {
                Text("No rounds yet. Tap “Add round” to record each hand.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(Array(game.rounds.enumerated()), id: \.element.id) { idx, round in
                    HStack(alignment: .top) {
                        Text("R\(idx + 1)").font(.subheadline.bold())
                            .frame(width: 34, alignment: .leading)
                        Text(roundSummary(round, game))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            store.deleteRound(gameID: gameID, roundID: round.id)
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 6)
                    Divider()
                }
            }
        }
        .cardStyle()
    }

    private func roundSummary(_ round: GameRound, _ game: Game) -> String {
        game.rankedSubjectIDs.compactMap { sid -> String? in
            let v = round.value(for: sid)
            let name = store.subject(sid, in: game).name
            return "\(name) \(v >= 0 ? "+" : "")\(v)"
        }.joined(separator: "   ")
    }
}

// MARK: - Winner banner

struct WinnerBanner: View {
    let subject: Subject
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "trophy.fill").foregroundStyle(Color(hex: "#F2C94C"))
            Text("\(subject.name) wins!").font(.headline)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(hex: subject.colorHex).opacity(0.18))
        )
    }
}

// MARK: - Subject (player or team) row

struct SubjectRow: View {
    let subject: Subject
    let total: Int
    var isWinner: Bool = false
    var isEliminated: Bool = false
    var isCurrentTurn: Bool = false
    var showButtons: Bool = true
    let onAdd: () -> Void
    let onSubtract: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            avatar

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(subject.name).font(.headline)
                    if isCurrentTurn {
                        Text("TURN").font(.caption2.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color(hex: subject.colorHex)))
                    }
                    if isWinner {
                        Image(systemName: "crown.fill").font(.caption).foregroundStyle(Color(hex: "#F2C94C"))
                    }
                    if isEliminated {
                        Text("OUT").font(.caption2.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Color.secondary))
                    }
                }
                if subject.isTeam, !subject.memberNames.isEmpty {
                    Text(subject.memberNames.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Text("\(total) pts")
                    .font(.title3.bold().monospacedDigit())
                    .foregroundStyle(Color(hex: subject.colorHex))
                    .contentTransition(.numericText(value: Double(total)))
                    .animation(.snappy, value: total)
            }

            Spacer()

            if showButtons {
                Button(action: onSubtract) {
                    Image(systemName: "minus").font(.title3.bold())
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color(uiColor: .tertiarySystemFill)))
                }
                .buttonStyle(.plain)
                Button(action: onAdd) {
                    Image(systemName: "plus").font(.title3.bold())
                        .frame(width: 44, height: 44).foregroundStyle(.white)
                        .background(Circle().fill(Color(hex: subject.colorHex)))
                }
                .buttonStyle(.plain)
            }
        }
        .opacity(isEliminated ? 0.5 : 1)
        .cardStyle()
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color(hex: subject.colorHex), lineWidth: isCurrentTurn ? 3 : 0)
        )
        .shadow(color: isCurrentTurn ? Color(hex: subject.colorHex).opacity(0.5) : .clear, radius: 8)
        .animation(.easeInOut(duration: 0.2), value: isCurrentTurn)
    }

    @ViewBuilder private var avatar: some View {
        if subject.isTeam {
            SymbolBadge(symbol: "person.2.fill", colorHex: subject.colorHex, size: 46)
        } else {
            Avatar(name: subject.name, colorHex: subject.colorHex, emoji: subject.emoji, size: 46)
        }
    }
}

// MARK: - Add round

struct AddRoundSheet: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID
    @State private var values: [UUID: String] = [:]

    private var game: Game? { store.games.first { $0.id == gameID } }

    var body: some View {
        NavigationStack {
            if let game {
                Form {
                    Section("Score this round") {
                        ForEach(game.rankedSubjectIDs, id: \.self) { sid in
                            let subj = store.subject(sid, in: game)
                            HStack(spacing: 12) {
                                if subj.isTeam {
                                    SymbolBadge(symbol: "person.2.fill", colorHex: subj.colorHex, size: 30)
                                } else {
                                    Avatar(name: subj.name, colorHex: subj.colorHex, emoji: subj.emoji, size: 30)
                                }
                                Text(subj.name)
                                Spacer()
                                TextField("0", text: Binding(
                                    get: { values[sid] ?? "" },
                                    set: { values[sid] = $0 }
                                ))
                                .keyboardType(.numbersAndPunctuation)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 80)
                                .textFieldStyle(.roundedBorder)
                            }
                        }
                    }
                }
                .navigationTitle("Round \(game.rounds.count + 1)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            var dict: [UUID: Int] = [:]
                            for sid in game.subjectIDs { dict[sid] = Int(values[sid] ?? "") ?? 0 }
                            store.addRound(gameID: gameID, values: dict)
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Timer

struct TimerCard: View {
    let duration: Int
    @State private var remaining: Int = 0
    @State private var running = false
    @State private var timer: Timer?

    var body: some View {
        VStack(spacing: 12) {
            Text(timeString(remaining == 0 && !running ? duration : remaining))
                .font(.system(size: 52, weight: .bold, design: .rounded).monospacedDigit())
            HStack(spacing: 12) {
                Button(running ? "Pause" : "Start") { running ? pause() : start() }
                    .buttonStyle(.borderedProminent)
                Button("Reset") { reset() }
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
        .onAppear { remaining = duration }
        .onDisappear { timer?.invalidate() }
    }

    private func start() {
        if remaining == 0 { remaining = duration }
        running = true
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if remaining > 0 { remaining -= 1 } else { pause() }
        }
    }
    private func pause() { running = false; timer?.invalidate() }
    private func reset() { pause(); remaining = duration }
    private func timeString(_ s: Int) -> String { String(format: "%02d:%02d", s / 60, s % 60) }
}

// MARK: - Add players mid-game (solo mode)

struct AddPlayersToGameSheet: View {
    @EnvironmentObject var store: GameStore
    @Environment(\.dismiss) private var dismiss
    let gameID: UUID
    @State private var selected: Set<UUID> = []

    private var existing: Set<UUID> {
        Set(store.games.first { $0.id == gameID }?.scores.map { $0.subjectID } ?? [])
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.players.filter { !existing.contains($0.id) }) { player in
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
            .navigationTitle("Add Players")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        store.addParticipants(Array(selected), to: gameID)
                        dismiss()
                    }.disabled(selected.isEmpty)
                }
            }
        }
    }
}
