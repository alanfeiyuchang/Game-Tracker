import Foundation

// MARK: - Player profile (shared library, reusable across games)

struct Player: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String = "#7B5EA7"
    var emoji: String? = nil          // optional emoji profile picture
}

// MARK: - Group of players (shared library)

struct PlayerGroup: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var symbol: String = "person.3.fill"
    var memberIDs: [UUID] = []
}

// MARK: - Team (per-game partnership of players)

struct Team: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String = "#7B5EA7"
    var memberIDs: [UUID] = []
}

// MARK: - In-game point-sharing group (members keep individual scores;
// adding to the group adds the same points to every member)

struct PlayGroup: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var colorHex: String = "#7B5EA7"
    var memberIDs: [UUID] = []
}

// MARK: - Archived game result (history)

struct ArchivedEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var subjectID: UUID
    var playerIDs: [UUID]      // member players (for a team/group) or [self] for a player
    var name: String
    var colorHex: String
    var emoji: String?
    var score: Int
    var isWinner: Bool
}

struct ArchivedGame: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var originGameID: UUID
    var name: String
    var symbol: String
    var colorHex: String
    var date: Date = Date()
    var entries: [ArchivedEntry] = []

    var winnerName: String? { entries.first(where: { $0.isWinner })?.name }
    var participantPlayerIDs: [UUID] { entries.flatMap { $0.playerIDs } }
}

// MARK: - Score for one scoring subject (a player, or a team)

struct ScoreEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var subjectID: UUID            // a player id (solo) or team id (team mode)
    var points: Int = 0
}

// MARK: - One recorded round / hand (rounds mode)

struct GameRound: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var values: [ScoreEntry] = []   // subjectID -> points scored that round
    func value(for subjectID: UUID) -> Int {
        values.first(where: { $0.subjectID == subjectID })?.points ?? 0
    }
}

// MARK: - How a game is won

enum WinMode: String, Codable, CaseIterable {
    case highest        // most points wins
    case lowest         // fewest points wins (golf, Hearts)
    case survival       // start with a value, last one above the floor wins (Magic)

    var label: String {
        switch self {
        case .highest: return "Highest score wins"
        case .lowest:  return "Lowest score wins"
        case .survival: return "Last one standing"
        }
    }
}

// MARK: - A game / match, with its own per-game settings

struct Game: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var symbol: String = "die.face.5.fill"
    var colorHex: String = "#7B5EA7"
    var createdAt: Date = Date()
    var scores: [ScoreEntry] = []          // running totals per subject (seeded at startValue)

    // Scoring rules
    var pointSteps: [Int] = [1, 3, 5, 10]
    var allowNegative: Bool = true
    var winMode: WinMode = .highest
    var startValue: Int = 0
    var targetScore: Int? = nil            // highest: first-to; lowest: ends when anyone reaches
    var eliminationFloor: Int = 0          // survival: out when total <= this

    // Teams
    var teamsEnabled: Bool = false
    var teams: [Team] = []

    // In-game point-sharing groups (solo mode)
    var playGroups: [PlayGroup] = []

    // Rounds
    var roundsEnabled: Bool = false
    var rounds: [GameRound] = []

    // Display / behavior
    var reorderAnimationEnabled: Bool = true

    // Turn tracking
    var turnEnabled: Bool = false
    var turnByGroup: Bool = false
    var currentTurnID: UUID? = nil

    // Timer
    var timerEnabled: Bool = false
    var timerDuration: Int = 60

    /// The group a player belongs to, if any (solo mode point-sharing groups).
    func group(of playerID: UUID) -> PlayGroup? {
        playGroups.first { $0.memberIDs.contains(playerID) }
    }

    // MARK: Derived

    /// Total for a subject = its seeded running score + the sum of any recorded rounds.
    func total(for subjectID: UUID) -> Int {
        let base = scores.first(where: { $0.subjectID == subjectID })?.points ?? 0
        let fromRounds = rounds.reduce(0) { $0 + $1.value(for: subjectID) }
        return base + fromRounds
    }

    var subjectIDs: [UUID] { scores.map { $0.subjectID } }

    func isEliminated(_ subjectID: UUID) -> Bool {
        winMode == .survival && total(for: subjectID) <= eliminationFloor
    }

    /// Subjects ranked best-first for the current win rule.
    var rankedSubjectIDs: [UUID] {
        subjectIDs.sorted { a, b in
            switch winMode {
            case .highest:  return total(for: a) > total(for: b)
            case .lowest:   return total(for: a) < total(for: b)
            case .survival: return total(for: a) > total(for: b)
            }
        }
    }

    /// The winner, if the game has reached its end condition. nil if still in progress.
    var winnerID: UUID? {
        switch winMode {
        case .highest:
            guard let t = targetScore, let top = rankedSubjectIDs.first, total(for: top) >= t else { return nil }
            return top
        case .lowest:
            guard let t = targetScore, subjectIDs.contains(where: { total(for: $0) >= t }) else { return nil }
            return rankedSubjectIDs.first
        case .survival:
            let alive = subjectIDs.filter { total(for: $0) > eliminationFloor }
            guard subjectIDs.count > 1, alive.count == 1 else { return nil }
            return alive.first
        }
    }
}

// MARK: - Defaults applied when creating a new game

struct AppSettings: Codable {
    var defaultPointSteps: [Int] = [1, 3, 5, 10]
    var defaultTimerEnabled: Bool = false
    var defaultTimerDuration: Int = 60
}

// MARK: - Game presets (quick setup for known game types)

struct GamePreset: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let colorHex: String
    let blurb: String
    /// Applies this preset's rules onto a game template.
    let apply: (inout Game) -> Void

    static let all: [GamePreset] = [
        GamePreset(id: "custom", name: "Custom", symbol: "slider.horizontal.3", colorHex: "#7B5EA7",
                   blurb: "Start blank and set your own rules") { _ in },
        GamePreset(id: "points", name: "First to 100", symbol: "flag.checkered", colorHex: "#2D9CDB",
                   blurb: "Highest score, race to a target") { g in
            g.winMode = .highest; g.targetScore = 100; g.pointSteps = [1, 5, 10]
        },
        GamePreset(id: "golf", name: "Golf", symbol: "figure.golf", colorHex: "#27AE60",
                   blurb: "Lowest score wins") { g in
            g.winMode = .lowest; g.pointSteps = [1, 2, 3]; g.roundsEnabled = true
        },
        GamePreset(id: "hearts", name: "Hearts", symbol: "suit.heart.fill", colorHex: "#EB5757",
                   blurb: "Lowest score; play to 100") { g in
            g.winMode = .lowest; g.targetScore = 100; g.pointSteps = [1, 5, 13]; g.roundsEnabled = true
        },
        GamePreset(id: "spades", name: "Spades", symbol: "suit.spade.fill", colorHex: "#333333",
                   blurb: "Teams, highest score to 500") { g in
            g.winMode = .highest; g.targetScore = 500; g.pointSteps = [10, 50, 100]
            g.teamsEnabled = true; g.roundsEnabled = true
        },
        GamePreset(id: "uno", name: "Uno / Rummy", symbol: "rectangle.on.rectangle.angled", colorHex: "#F2994A",
                   blurb: "Highest score, play to 500") { g in
            g.winMode = .highest; g.targetScore = 500; g.pointSteps = [5, 10, 25]; g.roundsEnabled = true
        },
        GamePreset(id: "magic", name: "Life Total", symbol: "heart.fill", colorHex: "#9B51E0",
                   blurb: "Start at 20, last one standing") { g in
            g.winMode = .survival; g.startValue = 20; g.eliminationFloor = 0; g.pointSteps = [1, 3, 5]
        },
        GamePreset(id: "sports", name: "Sports", symbol: "sportscourt.fill", colorHex: "#56CCF2",
                   blurb: "Two sides, highest score") { g in
            g.winMode = .highest; g.teamsEnabled = true; g.pointSteps = [1, 2, 3]
        },
    ]
}

// MARK: - Palette used when creating new people / games / teams

enum Palette {
    static let colors: [String] = [
        "#7B5EA7", "#E0567A", "#F2994A", "#27AE60",
        "#2D9CDB", "#EB5757", "#F2C94C", "#56CCF2",
        "#9B51E0", "#219653"
    ]
    static let gameSymbols: [String] = [
        "die.face.5.fill", "suit.club.fill", "suit.spade.fill", "puzzlepiece.fill",
        "checkerboard.rectangle", "target", "gamecontroller.fill", "crown.fill",
        "flag.checkered", "trophy.fill"
    ]
    static let groupSymbols: [String] = [
        "person.3.fill", "party.popper.fill", "flame.fill", "star.fill",
        "bolt.fill", "leaf.fill", "heart.fill", "shield.fill"
    ]
    static func randomColor() -> String { colors.randomElement() ?? "#7B5EA7" }

    static func initials(from name: String) -> String {
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        let s = String(letters).uppercased()
        return s.isEmpty ? "?" : s
    }
}
