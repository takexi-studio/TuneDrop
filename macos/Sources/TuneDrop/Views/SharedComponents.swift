import SwiftUI
import AppKit

struct ArtworkView: View {
    let urlString: String?
    var nsImage: NSImage? = nil
    var localFilePath: String? = nil
    var width: CGFloat = 56
    var height: CGFloat = 56
    var cornerRadius: CGFloat = 12
    var shadowColor: Color = .black.opacity(0.20)
    var shadowRadius: CGFloat = 10

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape
                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))

            if nsImage != nil || (localFilePath != nil && !(localFilePath?.isEmpty ?? true)) || (urlString != nil && !(urlString?.isEmpty ?? true)) {
                StudioArtworkImage(urlString: urlString, embeddedImage: nsImage, localFilePath: localFilePath) {
                    placeholderIcon
                }
            } else {
                placeholderIcon
            }
        }
        .frame(width: width, height: height)
        .clipShape(shape)
        .overlay(
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.35 : 0.75),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: shadowColor, radius: shadowRadius, y: shadowRadius * 0.45)
    }

    private var placeholderIcon: some View {
        Image(systemName: "music.note")
            .font(.system(size: min(width, height) * 0.34, weight: .medium))
            .foregroundStyle(.secondary)
    }
}

struct FormatBadge: View {
    let format: MediaFormat

    var body: some View {
        LiquidGlassBadge(text: format.shortLabel, tint: nil)
    }
}

struct CardSurface<Content: View>: View {
    var cornerRadius: CGFloat = 22
    var padding: CGFloat = 18
    @ViewBuilder let content: () -> Content

    var body: some View {
        LiquidGlassCard(cornerRadius: cornerRadius, padding: padding, content: content)
    }
}
