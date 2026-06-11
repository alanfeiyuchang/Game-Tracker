import SwiftUI

struct EmojiItem: Hashable {
    let emoji: String
    let keywords: String
    init(_ emoji: String, _ keywords: String) {
        self.emoji = emoji
        self.keywords = keywords
    }
}

enum EmojiCatalog {
    static let groups: [(name: String, items: [EmojiItem])] = [
        ("Smileys", [
            EmojiItem("😀", "grin happy smile"), EmojiItem("😃", "happy smile joy"),
            EmojiItem("😄", "laugh happy"), EmojiItem("😁", "grin beam"),
            EmojiItem("😅", "sweat laugh nervous"), EmojiItem("😂", "lol cry laugh tears"),
            EmojiItem("🙂", "smile slight"), EmojiItem("😉", "wink"),
            EmojiItem("😍", "love heart eyes"), EmojiItem("😘", "kiss love"),
            EmojiItem("😎", "cool sunglasses"), EmojiItem("🤩", "star struck excited"),
            EmojiItem("🤔", "think hmm"), EmojiItem("🤨", "skeptic eyebrow"),
            EmojiItem("😴", "sleep tired"), EmojiItem("😇", "angel halo"),
            EmojiItem("🥳", "party celebrate"), EmojiItem("😜", "tongue silly"),
            EmojiItem("😡", "angry mad rage"), EmojiItem("🤯", "mind blown shock"),
            EmojiItem("🥶", "cold freeze"), EmojiItem("🤓", "nerd geek smart"),
            EmojiItem("😈", "devil mischief"), EmojiItem("👻", "ghost spooky"),
            EmojiItem("🤖", "robot bot"), EmojiItem("👽", "alien"),
            EmojiItem("💀", "skull dead"), EmojiItem("🎃", "pumpkin halloween"),
        ]),
        ("People", [
            EmojiItem("👑", "crown king queen winner"), EmojiItem("🦸", "hero superhero"),
            EmojiItem("🥷", "ninja"), EmojiItem("🧙", "wizard mage"),
            EmojiItem("👶", "baby"), EmojiItem("👨", "man"),
            EmojiItem("👩", "woman"), EmojiItem("🧑", "person"),
            EmojiItem("👍", "thumbs up like"), EmojiItem("👏", "clap applause"),
            EmojiItem("🙌", "raise hands celebrate"), EmojiItem("💪", "muscle strong"),
            EmojiItem("🤝", "handshake deal"), EmojiItem("✌️", "peace victory"),
            EmojiItem("🫶", "heart hands love"), EmojiItem("🤙", "call shaka"),
        ]),
        ("Animals", [
            EmojiItem("🐶", "dog puppy"), EmojiItem("🐱", "cat kitty"),
            EmojiItem("🦊", "fox"), EmojiItem("🐯", "tiger"),
            EmojiItem("🦁", "lion"), EmojiItem("🐼", "panda bear"),
            EmojiItem("🐨", "koala"), EmojiItem("🐸", "frog"),
            EmojiItem("🐵", "monkey"), EmojiItem("🦄", "unicorn"),
            EmojiItem("🐝", "bee"), EmojiItem("🦋", "butterfly"),
            EmojiItem("🐢", "turtle"), EmojiItem("🐙", "octopus"),
            EmojiItem("🦈", "shark"), EmojiItem("🐲", "dragon"),
            EmojiItem("🦉", "owl"), EmojiItem("🦅", "eagle bird"),
            EmojiItem("🐺", "wolf"), EmojiItem("🐗", "boar"),
        ]),
        ("Food", [
            EmojiItem("🍕", "pizza"), EmojiItem("🍔", "burger"),
            EmojiItem("🌮", "taco"), EmojiItem("🍟", "fries"),
            EmojiItem("🍩", "donut"), EmojiItem("🍪", "cookie"),
            EmojiItem("🎂", "cake birthday"), EmojiItem("🍰", "cake slice"),
            EmojiItem("🍦", "ice cream"), EmojiItem("🍫", "chocolate"),
            EmojiItem("🍎", "apple"), EmojiItem("🍓", "strawberry"),
            EmojiItem("🍇", "grapes"), EmojiItem("🌶️", "pepper spicy hot"),
            EmojiItem("🍺", "beer"), EmojiItem("☕️", "coffee"),
        ]),
        ("Activities", [
            EmojiItem("🎲", "dice game board"), EmojiItem("🃏", "card joker"),
            EmojiItem("♟️", "chess pawn"), EmojiItem("🎯", "target dart"),
            EmojiItem("🎮", "game controller"), EmojiItem("🕹️", "joystick arcade"),
            EmojiItem("🏆", "trophy winner champion"), EmojiItem("🥇", "gold medal first"),
            EmojiItem("⚽️", "soccer football"), EmojiItem("🏀", "basketball"),
            EmojiItem("🏈", "football"), EmojiItem("⚾️", "baseball"),
            EmojiItem("🎾", "tennis"), EmojiItem("🎳", "bowling"),
            EmojiItem("🏓", "ping pong table tennis"), EmojiItem("🎱", "pool billiards eight"),
            EmojiItem("🎸", "guitar music"), EmojiItem("🎤", "mic sing"),
            EmojiItem("🎨", "art paint"), EmojiItem("🎭", "theater drama"),
        ]),
        ("Travel & Objects", [
            EmojiItem("🚀", "rocket space launch"), EmojiItem("✈️", "plane fly"),
            EmojiItem("🚗", "car"), EmojiItem("🏎️", "race car fast"),
            EmojiItem("⛵️", "boat sail"), EmojiItem("🏝️", "island beach"),
            EmojiItem("🔥", "fire hot lit"), EmojiItem("⭐️", "star"),
            EmojiItem("🌈", "rainbow"), EmojiItem("💎", "diamond gem"),
            EmojiItem("💰", "money bag"), EmojiItem("🎁", "gift present"),
            EmojiItem("💡", "idea light bulb"), EmojiItem("🔑", "key"),
            EmojiItem("⚡️", "bolt lightning power"), EmojiItem("🧩", "puzzle piece"),
        ]),
        ("Symbols", [
            EmojiItem("❤️", "heart love red"), EmojiItem("🧡", "heart orange"),
            EmojiItem("💛", "heart yellow"), EmojiItem("💚", "heart green"),
            EmojiItem("💙", "heart blue"), EmojiItem("💜", "heart purple"),
            EmojiItem("🖤", "heart black"), EmojiItem("✅", "check done"),
            EmojiItem("⭐️", "star favorite"), EmojiItem("💯", "hundred perfect"),
            EmojiItem("🆒", "cool"), EmojiItem("🔆", "bright"),
        ]),
    ]

    static let all: [EmojiItem] = groups.flatMap { $0.items }
}

struct EmojiPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: String?
    @State private var query = ""

    private let columns = [GridItem(.adaptive(minimum: 46), spacing: 8)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if query.isEmpty {
                        clearButton
                        ForEach(EmojiCatalog.groups, id: \.name) { group in
                            section(group.name, group.items)
                        }
                    } else {
                        let results = EmojiCatalog.all.filter { matches($0) }
                        if results.isEmpty {
                            Text("No emoji found for “\(query)”")
                                .foregroundStyle(.secondary)
                                .padding()
                        } else {
                            section("Results", results)
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("Choose Emoji")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search emoji (e.g. dog, fire, win)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onAppear {
                if let q = ProcessInfo.processInfo.environment["DEMO_EMOJI_QUERY"] { query = q }
            }
        }
    }

    private var clearButton: some View {
        Button {
            selection = nil
            dismiss()
        } label: {
            Label("Use initials instead", systemImage: "textformat")
                .font(.subheadline)
        }
    }

    private func section(_ title: String, _ items: [EmojiItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(items, id: \.self) { item in
                    Button {
                        selection = item.emoji
                        dismiss()
                    } label: {
                        Text(item.emoji)
                            .font(.system(size: 30))
                            .frame(width: 46, height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selection == item.emoji ? Color.accentColor.opacity(0.25) : Color(uiColor: .secondarySystemBackground))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func matches(_ item: EmojiItem) -> Bool {
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        return item.keywords.contains(q) || item.emoji == q
    }
}
