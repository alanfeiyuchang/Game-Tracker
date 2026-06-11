import Foundation
import SwiftUI

/// A scoring subject resolved for display — either a player or a team.
struct Subject: Identifiable, Hashable {
    let id: UUID
    let name: String
    let colorHex: String
    let emoji: String?
    let memberNames: [String]
    let isTeam: Bool
}

@MainActor
final class GameStore: ObservableObject {
    @Published var players: [Player] = []
    @Published var groups: [PlayerGroup] = []
    @Published var games: [Game] = []
    @Published var archivedGames: [ArchivedGame] = []
    @Published var settings: AppSettings = AppSettings()

    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("gametracker.json")
    }()

    private struct Snapshot: Codable {
        var players: [Player]
        var groups: [PlayerGroup]
        var games: [Game]
        var archivedGames: [ArchivedGame] = []
        var settings: AppSettings
    }

    init() { load() }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            seed()
            return
        }
        players = snap.players
        groups = snap.groups
        games = snap.games
        archivedGames = snap.archivedGames
        settings = snap.settings
    }

    func save() {
        let snap = Snapshot(players: players, groups: groups, games: games, archivedGames: archivedGames, settings: settings)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: People

    @discardableResult
    func addPlayer(name: String, colorHex: String? = nil, emoji: String? = nil) -> UUID? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let p = Player(name: trimmed, colorHex: colorHex ?? Palette.randomColor(), emoji: emoji)
        players.append(p)
        save()
        return p.id
    }

    func updatePlayer(_ player: Player) {
        guard let idx = players.firstIndex(where: { $0.id == player.id }) else { return }
        players[idx] = player
        save()
    }

    func deletePlayer(_ player: Player) {
        players.removeAll { $0.id == player.id }
        for i in groups.indices { groups[i].memberIDs.removeAll { $0 == player.id } }
        for gi in games.indices {
            games[gi].scores.removeAll { $0.subjectID == player.id }
            for ti in games[gi].teams.indices { games[gi].teams[ti].memberIDs.removeAll { $0 == player.id } }
        }
        save()
    }

    func player(_ id: UUID) -> Player? { players.first { $0.id == id } }

    // MARK: Groups

    func addGroup(name: String, memberIDs: [UUID], symbol: String = "person.3.fill") {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        groups.append(PlayerGroup(name: trimmed, symbol: symbol, memberIDs: memberIDs))
        save()
    }

    func updateGroup(_ group: PlayerGroup) {
        guard let idx = groups.firstIndex(where: { $0.id == group.id }) else { return }
        groups[idx] = group
        save()
    }

    func deleteGroup(_ group: PlayerGroup) {
        groups.removeAll { $0.id == group.id }
        save()
    }

    // MARK: Subjects (player or team resolver)

    func subject(_ id: UUID, in game: Game) -> Subject {
        if game.teamsEnabled, let t = game.teams.first(where: { $0.id == id }) {
            let members = t.memberIDs.compactMap { player($0)?.name }
            return Subject(id: id, name: t.name, colorHex: t.colorHex, emoji: nil, memberNames: members, isTeam: true)
        }
        if let p = player(id) {
            return Subject(id: id, name: p.name, colorHex: p.colorHex, emoji: p.emoji, memberNames: [], isTeam: false)
        }
        return Subject(id: id, name: "—", colorHex: "#9AA0A6", emoji: nil, memberNames: [], isTeam: false)
    }

    // MARK: Games

    /// Create a game from a configured template plus the chosen player ids.
    func createGame(template: Game, participantIDs: [UUID]) {
        var g = template
        g.id = UUID()
        g.createdAt = Date()
        if g.name.trimmingCharacters(in: .whitespaces).isEmpty { g.name = "Game" }

        if g.teamsEnabled {
            // Split players into two starter teams; refine later in settings.
            var teamA = Team(name: "Team 1", colorHex: "#2D9CDB")
            var teamB = Team(name: "Team 2", colorHex: "#EB5757")
            for (i, pid) in participantIDs.enumerated() {
                if i % 2 == 0 { teamA.memberIDs.append(pid) } else { teamB.memberIDs.append(pid) }
            }
            g.teams = [teamA, teamB]
            g.scores = g.teams.map { ScoreEntry(subjectID: $0.id, points: g.startValue) }
        } else {
            g.scores = participantIDs.map { ScoreEntry(subjectID: $0, points: g.startValue) }
        }
        games.insert(g, at: 0)
        save()
    }

    func updateGame(_ game: Game) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[idx] = game
        save()
    }

    func deleteGame(_ game: Game) {
        games.removeAll { $0.id == game.id }
        save()
    }

    func binding(for game: Game) -> Binding<Game>? { gameBinding(game.id) }

    func gameBinding(_ id: UUID) -> Binding<Game>? {
        guard games.contains(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { self.games.first(where: { $0.id == id }) ?? Game(name: "") },
            set: { newValue in
                if let idx = self.games.firstIndex(where: { $0.id == id }) {
                    self.games[idx] = newValue
                    self.save()
                }
            }
        )
    }

    // MARK: Scoring

    func adjust(gameID: UUID, subjectID: UUID, by delta: Int) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        let floor = games[gi].allowNegative ? Int.min : 0
        if let si = games[gi].scores.firstIndex(where: { $0.subjectID == subjectID }) {
            games[gi].scores[si].points = max(floor, games[gi].scores[si].points + delta)
        } else {
            games[gi].scores.append(ScoreEntry(subjectID: subjectID, points: max(floor, delta)))
        }
        save()
    }

    func addParticipants(_ ids: [UUID], to gameID: UUID) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        let start = games[gi].startValue
        for id in ids where !games[gi].scores.contains(where: { $0.subjectID == id }) {
            games[gi].scores.append(ScoreEntry(subjectID: id, points: start))
        }
        save()
    }

    func removeSubject(_ subjectID: UUID, from gameID: UUID) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        games[gi].scores.removeAll { $0.subjectID == subjectID }
        games[gi].teams.removeAll { $0.id == subjectID }
        for ri in games[gi].rounds.indices { games[gi].rounds[ri].values.removeAll { $0.subjectID == subjectID } }
        save()
    }

    func resetScores(gameID: UUID) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        let start = games[gi].startValue
        for i in games[gi].scores.indices { games[gi].scores[i].points = start }
        games[gi].rounds.removeAll()
        save()
    }

    // MARK: Rounds

    func addRound(gameID: UUID, values: [UUID: Int]) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        let entries = values.map { ScoreEntry(subjectID: $0.key, points: $0.value) }
        games[gi].rounds.append(GameRound(values: entries))
        save()
    }

    func deleteRound(gameID: UUID, roundID: UUID) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        games[gi].rounds.removeAll { $0.id == roundID }
        save()
    }

    // MARK: Teams

    func addTeam(gameID: UUID, name: String, colorHex: String, memberIDs: [UUID]) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        let team = Team(name: name.isEmpty ? "Team" : name, colorHex: colorHex, memberIDs: memberIDs)
        games[gi].teams.append(team)
        games[gi].scores.append(ScoreEntry(subjectID: team.id, points: games[gi].startValue))
        save()
    }

    func updateTeam(gameID: UUID, team: Team) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }),
              let ti = games[gi].teams.firstIndex(where: { $0.id == team.id }) else { return }
        games[gi].teams[ti] = team
        save()
    }

    func setCurrentTurn(gameID: UUID, _ id: UUID?) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        games[gi].currentTurnID = id
        save()
    }

    // MARK: In-game point-sharing groups

    func addPlayGroup(gameID: UUID, name: String, colorHex: String, memberIDs: [UUID]) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        // a player can only be in one group
        for i in games[gi].playGroups.indices { games[gi].playGroups[i].memberIDs.removeAll { memberIDs.contains($0) } }
        games[gi].playGroups.removeAll { $0.memberIDs.isEmpty }
        games[gi].playGroups.append(PlayGroup(name: name.isEmpty ? "Group" : name, colorHex: colorHex, memberIDs: memberIDs))
        save()
    }

    func ungroup(gameID: UUID, groupID: UUID) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        games[gi].playGroups.removeAll { $0.id == groupID }
        if let cur = games[gi].currentTurnID, cur == groupID { games[gi].currentTurnID = nil }
        save()
    }

    /// Add `delta` to every member of a play-group (members keep individual scores).
    func adjustGroup(gameID: UUID, groupID: UUID, by delta: Int) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }),
              let grp = games[gi].playGroups.first(where: { $0.id == groupID }) else { return }
        for pid in grp.memberIDs { adjust(gameID: gameID, subjectID: pid, by: delta) }
    }

    func archiveAndReset(gameID: UUID) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }) else { return }
        let g = games[gi]
        var entries: [ArchivedEntry] = []
        for sid in g.rankedSubjectIDs {
            let subj = subject(sid, in: g)
            let playerIDs: [UUID] = subj.isTeam ? (g.teams.first(where: { $0.id == sid })?.memberIDs ?? []) : [sid]
            entries.append(ArchivedEntry(subjectID: sid, playerIDs: playerIDs, name: subj.name,
                                         colorHex: subj.colorHex, emoji: subj.emoji,
                                         score: g.total(for: sid), isWinner: g.winnerID == sid || g.rankedSubjectIDs.first == sid))
        }
        let archived = ArchivedGame(originGameID: g.id, name: g.name, symbol: g.symbol, colorHex: g.colorHex, entries: entries)
        archivedGames.insert(archived, at: 0)
        // reset live game
        let start = games[gi].startValue
        for i in games[gi].scores.indices { games[gi].scores[i].points = start }
        games[gi].rounds.removeAll()
        games[gi].currentTurnID = nil
        save()
    }

    func setTeamsEnabled(gameID: UUID, _ on: Bool) {
        guard let gi = games.firstIndex(where: { $0.id == gameID }), games[gi].teamsEnabled != on else { return }
        var g = games[gi]
        if on {
            let pids = g.scores.map { $0.subjectID }
            var a = Team(name: "Team 1", colorHex: "#2D9CDB")
            var b = Team(name: "Team 2", colorHex: "#EB5757")
            for (i, p) in pids.enumerated() { if i % 2 == 0 { a.memberIDs.append(p) } else { b.memberIDs.append(p) } }
            g.teams = [a, b]
            g.teamsEnabled = true
            g.scores = g.teams.map { ScoreEntry(subjectID: $0.id, points: g.startValue) }
        } else {
            let pids = g.teams.flatMap { $0.memberIDs }
            g.teamsEnabled = false
            g.teams = []
            g.scores = pids.map { ScoreEntry(subjectID: $0, points: g.startValue) }
        }
        g.rounds.removeAll()
        games[gi] = g
        save()
    }

    // MARK: Seed data (first launch)

    private func seed() {
        let names: [(String, String)] = [
            ("Alex", "#7B5EA7"), ("Sam", "#E0567A"),
            ("Jordan", "#2D9CDB"), ("Riley", "#27AE60")
        ]
        players = names.map { Player(name: $0.0, colorHex: $0.1) }
        groups = [PlayerGroup(name: "Game Night", symbol: "party.popper.fill", memberIDs: players.map { $0.id })]

        var demo = Game(name: "Catan", symbol: "die.face.5.fill")
        demo.scores = [
            ScoreEntry(subjectID: players[0].id, points: 7),
            ScoreEntry(subjectID: players[1].id, points: 5),
            ScoreEntry(subjectID: players[2].id, points: 9),
            ScoreEntry(subjectID: players[3].id, points: 4)
        ]
        games = [demo]
        settings = AppSettings()
        save()
    }
}
