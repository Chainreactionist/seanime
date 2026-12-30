import SwiftUI

// MARK: - Design Tokens (heyimjames/ios-design-skills — The Final 5%)

enum AniwatchTheme {
    static let canvas = Color.black
    static let surface = Color(red: 0.08, green: 0.08, blue: 0.09)
    static let surfaceElevated = Color(red: 0.12, green: 0.12, blue: 0.14)
    static let hairline = Color.white.opacity(0.08)
    static let accent = Color(red: 97.0 / 255.0, green: 82.0 / 255.0, blue: 223.0 / 255.0)
    static let accentSoft = Color(red: 159.0 / 255.0, green: 146.0 / 255.0, blue: 255.0 / 255.0)
}

enum AniwatchMotion {
    static let press: Animation = .spring(duration: 0.16, bounce: 0)
    static let release: Animation = .spring(duration: 0.30, bounce: 0.25)
    static let sheet: Animation = .spring(duration: 0.42, bounce: 0.18)
    static let hero: Animation = .spring(duration: 0.42, bounce: 0.16)
    static let subtle: Animation = .spring(duration: 0.32, bounce: 0.12)

    static func stagger(_ index: Int) -> Animation {
        .spring(duration: 0.40, bounce: 0.16).delay(Double(min(index, 8)) * 0.04)
    }
}

// MARK: - Pressable Button Style (0.97 scale + spring)

struct AniwatchPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(configuration.isPressed ? AniwatchMotion.press : AniwatchMotion.release, value: configuration.isPressed)
    }
}

// MARK: - Skeleton Shimmer

struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                LinearGradient(
                    colors: [
                        .clear,
                        Color.white.opacity(0.08),
                        .clear,
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .offset(x: phase * 220)
                .mask(content)
            }
            .onAppear {
                withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                    phase = 1.6
                }
            }
    }
}

extension View {
    func aniwatchShimmer() -> some View {
        modifier(ShimmerModifier())
    }
}

// MARK: - Artwork Loader with Continuous Corners

struct ArtworkImage: View {
    let urlString: String?
    var cornerRadius: CGFloat = 14

    var body: some View {
        Color.clear
            .overlay {
                if let urlString, let url = URL(string: urlString) {
                    AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.25))) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        case .failure:
                            placeholder
                        case .empty:
                            placeholder.aniwatchShimmer()
                        @unknown default:
                            placeholder
                        }
                    }
                } else {
                    placeholder
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(AniwatchTheme.hairline, lineWidth: 0.5)
            )
    }

    private var placeholder: some View {
        ZStack {
            AniwatchTheme.surfaceElevated
            Image(systemName: "play.tv")
                .font(.title3)
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
    }
}
