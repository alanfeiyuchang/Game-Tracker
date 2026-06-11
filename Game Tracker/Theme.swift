import SwiftUI

extension Color {
    init(hex: String) {
        let cleaned = hex.replacingOccurrences(of: "#", with: "")
        let scanner = Scanner(string: cleaned)
        var rgb: UInt64 = 0
        scanner.scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

/// Round avatar showing a person's emoji (if set) or their initials over their color.
struct Avatar: View {
    let name: String
    let colorHex: String
    var emoji: String? = nil
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: colorHex))
            if let emoji, !emoji.isEmpty {
                Text(emoji)
                    .font(.system(size: size * 0.55))
            } else {
                Text(Palette.initials(from: name))
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Rounded badge showing an SF Symbol over a tinted background (games / groups).
struct SymbolBadge: View {
    let symbol: String
    let colorHex: String
    var size: CGFloat = 46

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color(hex: colorHex).opacity(0.18))
            Image(systemName: symbol)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(Color(hex: colorHex))
        }
        .frame(width: size, height: size)
    }
}

/// Horizontal row of selectable color swatches.
struct ColorRow: View {
    @Binding var selection: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Palette.colors, id: \.self) { c in
                    Circle()
                        .fill(Color(hex: c))
                        .frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(Color.primary, lineWidth: selection == c ? 3 : 0))
                        .onTapGesture { selection = c }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

extension View {
    func cardStyle() -> some View {
        self
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
    }
}
