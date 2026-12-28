import SwiftUI
import AppKit

// MARK: - Motion Curves

enum LiquidMotion {
    /// Tactile bouncy glass swell (inspired by liquidglass.onemorethink.dev ζ ≈ 0.45)
    static let glassSwell = Animation.spring(response: 0.34, dampingFraction: 0.58)
    /// Crisp elastic spring for traveling lenses, tabs, switches, and droplet merges
    static let glassLens = Animation.spring(response: 0.38, dampingFraction: 0.76)
    /// Dramatic yet airy unfold when parsed artwork & studio stage appear
    static let glassUnfold = Animation.spring(response: 0.56, dampingFraction: 0.80)
    /// Quick smooth swap
    static let glassSwap = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.28)
    /// Rising toast arrival
    static let glassArrive = Animation.spring(response: 0.44, dampingFraction: 0.76)
}

// MARK: - Achromatic & Adaptive Studio Palette

enum StudioTone {
    /// High-contrast monochrome primary ink: deep obsidian in Light Mode, pure alabaster in Dark Mode
    static func prominentFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.96) : Color(white: 0.11)
    }

    static func prominentForeground(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.08) : Color.white
    }

    /// Adaptive accent: prefers extracted album-art dominant color when available, otherwise restrained studio monochrome
    static func adaptiveAccent(palette: [Color], scheme: ColorScheme) -> Color {
        if let first = palette.first {
            return first
        }
        return scheme == .dark ? Color(white: 0.92) : Color(white: 0.14)
    }
}

// MARK: - Achromatic Liquid Glass Backdrop (Idle = pure pearl/obsidian; Active = album-art ambient glow)

struct AchromaticLiquidBackdrop: View {
    let paletteColors: [Color]
    let artworkURLString: String?
    var isParsing: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @State private var drift = false

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 720)
            let h = max(geo.size.height, 560)
            let hasArtworkColor = !paletteColors.isEmpty

            ZStack {
                // 1. Warm architectural gallery satin canvas (Light) / Audiophile obsidian listening room (Dark)
                if colorScheme == .dark {
                    LinearGradient(
                        colors: [
                            Color(red: 0.072, green: 0.074, blue: 0.084),
                            Color(red: 0.045, green: 0.047, blue: 0.055),
                            Color(red: 0.062, green: 0.064, blue: 0.074)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                } else {
                    LinearGradient(
                        colors: [
                            Color(red: 0.925, green: 0.918, blue: 0.902),
                            Color(red: 0.878, green: 0.872, blue: 0.858),
                            Color(red: 0.912, green: 0.908, blue: 0.896)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }

                // 2. Sculpted overhead studio gallery spotlight behind the turntable
                let spotlightColor: Color = colorScheme == .dark
                    ? Color.white.opacity(hasArtworkColor ? 0.05 : 0.09)
                    : Color.white.opacity(hasArtworkColor ? 0.45 : 0.78)

                Circle()
                    .fill(RadialGradient(colors: [spotlightColor, .clear], center: .center, startRadius: 10, endRadius: w * 0.48))
                    .frame(width: w * 0.92, height: w * 0.92)
                    .offset(x: drift ? -w * 0.04 : w * 0.04, y: -h * 0.08)
                    .blur(radius: 30)

                // Soft architectural perimeter vignette so glass surfaces pop with depth
                RadialGradient(
                    colors: [
                        .clear,
                        Color.black.opacity(colorScheme == .dark ? 0.34 : 0.08)
                    ],
                    center: .center,
                    startRadius: min(w, h) * 0.30,
                    endRadius: max(w, h) * 0.72
                )

                // Whisper-fine horizontal brushed-aluminum micro-grain (Braun / Bang & Olufsen tactile depth)
                Canvas { ctx, size in
                    let lineColor = colorScheme == .dark
                        ? Color.white.opacity(0.018)
                        : Color.black.opacity(0.016)
                    var y: CGFloat = 0
                    while y < size.height {
                        let rect = CGRect(x: 0, y: y, width: size.width, height: 0.75)
                        ctx.fill(Path(rect), with: .color(lineColor))
                        y += 3.0
                    }
                }
                .allowsHitTesting(false)

                // 3. Parsing whisper-cool prismatic halo pulse
                if isParsing {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (colorScheme == .dark ? Color.white : Color(red: 0.60, green: 0.78, blue: 0.98))
                                        .opacity(colorScheme == .dark ? 0.11 : 0.24),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: w * 0.32
                            )
                        )
                        .frame(width: w * 0.62, height: w * 0.62)
                        .scaleEffect(drift ? 1.08 : 0.94)
                        .transition(.opacity.animation(.easeInOut(duration: 0.5)))
                }

                // 4. Real extracted album-artwork ambient light field (only active when a song is loaded!)
                if hasArtworkColor {
                    let c1 = paletteColors[0]
                    let c2 = paletteColors.count > 1 ? paletteColors[1] : c1.opacity(0.8)
                    let c3 = paletteColors.count > 2 ? paletteColors[2] : c1.opacity(0.6)
                    let glowStrength: Double = colorScheme == .dark ? 0.34 : 0.26

                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [c1.opacity(glowStrength), .clear], center: .center, startRadius: 10, endRadius: w * 0.46))
                            .frame(width: w * 0.86, height: w * 0.86)
                            .offset(x: drift ? -w * 0.16 : -w * 0.24, y: drift ? -h * 0.14 : -h * 0.22)
                            .blur(radius: 50)

                        Circle()
                            .fill(RadialGradient(colors: [c2.opacity(glowStrength * 0.85), .clear], center: .center, startRadius: 10, endRadius: w * 0.40))
                            .frame(width: w * 0.76, height: w * 0.76)
                            .offset(x: drift ? w * 0.24 : w * 0.16, y: drift ? -h * 0.04 : -h * 0.16)
                            .blur(radius: 56)

                        Circle()
                            .fill(RadialGradient(colors: [c3.opacity(glowStrength * 0.75), .clear], center: .center, startRadius: 10, endRadius: w * 0.38))
                            .frame(width: w * 0.70, height: w * 0.70)
                            .offset(x: drift ? w * 0.04 : -w * 0.08, y: drift ? h * 0.28 : h * 0.18)
                            .blur(radius: 60)
                    }
                    .transition(.opacity.animation(.easeInOut(duration: 0.95)))
                }

                // 5. Ultra-soft artwork color wash for organic depth
                if let artworkURLString, let url = URL(string: artworkURLString) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h)
                                .blur(radius: 110)
                                .saturation(1.25)
                                .opacity(colorScheme == .dark ? 0.18 : 0.12)
                                .transition(.opacity.animation(.easeInOut(duration: 0.9)))
                        }
                    }
                }
            }
            .animation(.easeInOut(duration: 1.0), value: hasArtworkColor)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 13).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

// MARK: - Pointer-Tracking Specular Rim Highlight (Subtle, crystal-clean Apple optics)

struct DynamicSpecularHighlightModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    var intensity: Double = 1.0

    @Environment(\.colorScheme) private var colorScheme
    @State private var hoverPoint: CGPoint? = nil
    @State private var viewSize: CGSize = .zero

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { viewSize = geo.size }
                        .onChange(of: geo.size) { _, newSize in viewSize = newSize }
                }
            )
            .overlay {
                ZStack {
                    // Crisp top-lit crystalline rim
                    shape
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity((colorScheme == .dark ? 0.26 : 0.88) * intensity),
                                    Color.white.opacity((colorScheme == .dark ? 0.06 : 0.28) * intensity),
                                    Color.white.opacity((colorScheme == .dark ? 0.14 : 0.52) * intensity)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )

                    // Pointer-following specular sheen & rim flare
                    if let point = hoverPoint, viewSize.width > 1, viewSize.height > 1 {
                        let unit = UnitPoint(
                            x: min(max(point.x / viewSize.width, 0), 1),
                            y: min(max(point.y / viewSize.height, 0), 1)
                        )
                        let radius = max(viewSize.width, viewSize.height) * 0.48

                        shape
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity((colorScheme == .dark ? 0.08 : 0.24) * intensity),
                                        Color.clear
                                    ],
                                    center: unit,
                                    startRadius: 2,
                                    endRadius: radius * 0.65
                                )
                            )

                        shape
                            .strokeBorder(
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity((colorScheme == .dark ? 0.65 : 1.0) * intensity),
                                        Color.white.opacity(0.18 * intensity),
                                        Color.clear
                                    ],
                                    center: unit,
                                    startRadius: 2,
                                    endRadius: radius * 0.52
                                ),
                                lineWidth: 1.25
                            )
                    }
                }
                .allowsHitTesting(false)
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoverPoint = location
                case .ended:
                    withAnimation(.easeOut(duration: 0.26)) {
                        hoverPoint = nil
                    }
                }
            }
    }
}

// MARK: - Native macOS 26 Liquid Glass Surface

enum LiquidGlassMaterialStyle {
    case regular
    case clear
    case prominent
    case tinted(Color)
}

struct LiquidGlassSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let style: LiquidGlassMaterialStyle
    let interactive: Bool
    let specularIntensity: Double

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        Group {
            if #available(macOS 26.0, *) {
                applyNativeGlass(to: content)
            } else {
                applyFallbackGlass(to: content)
            }
        }
        .modifier(DynamicSpecularHighlightModifier(shape: shape, intensity: specularIntensity))
    }

    @available(macOS 26.0, *)
    @ViewBuilder
    private func applyNativeGlass(to content: Content) -> some View {
        switch style {
        case .regular:
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        case .clear:
            content.glassEffect(interactive ? .clear.interactive() : .clear, in: shape)
        case .prominent:
            let fill = StudioTone.prominentFill(for: colorScheme)
            content
                .background(
                    ZStack {
                        shape.fill(fill)
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.25 : 0.16),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                )
                .clipShape(shape)
        case .tinted(let tintColor):
            content.glassEffect(
                interactive ? .regular.tint(tintColor.opacity(0.84)).interactive() : .regular.tint(tintColor.opacity(0.80)),
                in: shape
            )
        }
    }

    @ViewBuilder
    private func applyFallbackGlass(to content: Content) -> some View {
        switch style {
        case .regular:
            content.background(.ultraThinMaterial, in: shape)
        case .clear:
            content.background(
                shape.fill(Color.white.opacity(colorScheme == .dark ? 0.07 : 0.45))
                    .background(.ultraThinMaterial, in: shape)
            )
        case .prominent:
            content.background(StudioTone.prominentFill(for: colorScheme), in: shape)
        case .tinted(let tintColor):
            content.background(tintColor.opacity(0.85), in: shape)
        }
    }
}

extension View {
    func liquidGlassSurface<S: InsettableShape>(
        in shape: S,
        style: LiquidGlassMaterialStyle = .regular,
        interactive: Bool = false,
        specularIntensity: Double = 1.0
    ) -> some View {
        modifier(LiquidGlassSurfaceModifier(
            shape: shape,
            style: style,
            interactive: interactive,
            specularIntensity: specularIntensity
        ))
    }

    @ViewBuilder
    func liquidGlassContainer(spacing: CGFloat = 10) -> some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                self
            }
        } else {
            self
        }
    }

    @ViewBuilder
    func liquidGlassMorphID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffectID(id, in: namespace)
        } else {
            self
        }
    }
}

// MARK: - Frosted Crystalline Surface Card

struct LiquidGlassCard<Content: View>: View {
    var cornerRadius: CGFloat = 22
    var padding: CGFloat = 18
    @Environment(\.colorScheme) private var colorScheme
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content()
            .padding(padding)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.032)
                            : Color.white.opacity(0.56)
                    )
                }
            }
            .clipShape(shape)
            .modifier(DynamicSpecularHighlightModifier(shape: shape, intensity: 0.9))
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.06),
                radius: colorScheme == .dark ? 22 : 16,
                x: 0,
                y: 8
            )
    }
}

// MARK: - LiquidGlassButton (32 / 40 / 48 px uniform scale)

enum LiquidButtonSize {
    case sm // 32 px
    case md // 40 px
    case lg // 48 px

    var height: CGFloat {
        switch self {
        case .sm: return 32
        case .md: return 40
        case .lg: return 48
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .sm: return 13
        case .md: return 17
        case .lg: return 22
        }
    }

    var fontSize: CGFloat {
        switch self {
        case .sm: return 12
        case .md: return 13
        case .lg: return 14.5
        }
    }
}

struct LiquidGlassButton<Label: View>: View {
    var size: LiquidButtonSize = .md
    var style: LiquidGlassMaterialStyle = .clear
    var iconOnly: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void
    @ViewBuilder let label: () -> Label

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        let shape = Capsule()
        Button(action: action) {
            label()
                .font(.system(size: size.fontSize, weight: .medium))
                .foregroundStyle(foregroundColor)
                .frame(minWidth: iconOnly ? size.height : nil, minHeight: size.height)
                .padding(.horizontal, iconOnly ? 0 : size.horizontalPadding)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .liquidGlassSurface(
            in: shape,
            style: isDisabled ? .clear : style,
            interactive: !isDisabled,
            specularIntensity: isHovered ? 1.25 : 0.9
        )
        .scaleEffect(isPressed ? 0.96 : (isHovered && !isDisabled ? 1.025 : 1.0))
        .opacity(isDisabled ? 0.38 : 1.0)
        .animation(LiquidMotion.glassSwell, value: isHovered)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPressed)
        .onHover { isHovered = $0 }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in if !isDisabled { isPressed = true } }
                .onEnded { _ in isPressed = false }
        )
    }

    private var foregroundColor: Color {
        switch style {
        case .prominent:
            return StudioTone.prominentForeground(for: colorScheme)
        case .tinted:
            return .white
        case .clear, .regular:
            return .primary
        }
    }
}

// MARK: - LiquidGlassActionButton (Signature Merging Droplet CTA)

struct LiquidGlassActionButton: View {
    let title: String
    let systemImage: String
    var accentColor: Color? = nil
    var isDisabled: Bool = false
    let action: () -> Void

    @Namespace private var dropletNS
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered = false
    @State private var isMerged = false

    private var pillStyle: LiquidGlassMaterialStyle {
        if isDisabled { return .clear }
        if let accentColor { return .tinted(accentColor) }
        return .prominent
    }

    private var labelColor: Color {
        if accentColor != nil { return .white }
        return StudioTone.prominentForeground(for: colorScheme)
    }

    var body: some View {
        HStack(spacing: isMerged ? -6 : (isHovered ? 6 : 10)) {
            Button(action: trigger) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .contentTransition(.interpolate)
                    if isMerged {
                        Image(systemName: systemImage)
                            .font(.system(size: 14, weight: .bold))
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .foregroundStyle(labelColor)
                .frame(height: 46)
                .padding(.horizontal, 24)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .liquidGlassSurface(
                in: Capsule(),
                style: pillStyle,
                interactive: !isDisabled,
                specularIntensity: isHovered ? 1.3 : 1.0
            )
            .liquidGlassMorphID("ctaBody", in: dropletNS)

            if !isMerged {
                Button(action: trigger) {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(labelColor)
                        .frame(width: 46, height: 46)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
                .liquidGlassSurface(
                    in: Circle(),
                    style: pillStyle,
                    interactive: !isDisabled,
                    specularIntensity: isHovered ? 1.35 : 1.05
                )
                .liquidGlassMorphID("ctaDroplet", in: dropletNS)
                .transition(.scale(scale: 0.5).combined(with: .opacity))
            }
        }
        .liquidGlassContainer(spacing: 14)
        .scaleEffect(isHovered && !isDisabled ? 1.02 : 1.0)
        .opacity(isDisabled ? 0.4 : 1.0)
        .shadow(
            color: (accentColor ?? Color.black).opacity(colorScheme == .dark ? 0.35 : 0.16),
            radius: isHovered ? 16 : 10,
            y: 5
        )
        .animation(LiquidMotion.glassSwell, value: isHovered)
        .animation(LiquidMotion.glassLens, value: isMerged)
        .onHover { isHovered = $0 }
    }

    private func trigger() {
        guard !isDisabled else { return }
        withAnimation(LiquidMotion.glassLens) {
            isMerged = true
        }
        action()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            withAnimation(LiquidMotion.glassSwell) {
                isMerged = false
            }
        }
    }
}

// MARK: - LiquidGlassTabs (Monochrome Crystal Traveling Lens)

struct LiquidGlassTabs<Option: Identifiable & Hashable, Content: View>: View {
    let options: [Option]
    @Binding var selection: Option
    var height: CGFloat = 40
    var useProminentLens: Bool = false
    @ViewBuilder let itemContent: (Option, Bool) -> Content

    @Namespace private var lensNS
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let isSelected = selection == option
                Button {
                    withAnimation(LiquidMotion.glassLens) {
                        selection = option
                    }
                } label: {
                    itemContent(option, isSelected)
                        .frame(maxWidth: .infinity)
                        .frame(height: height - 8)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(StudioTone.prominentFill(for: colorScheme))
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.45 : 0.22), lineWidth: 0.8)
                            )
                            .matchedGeometryEffect(id: "travelingLens", in: lensNS)
                            .shadow(
                                color: Color.black.opacity(colorScheme == .dark ? 0.30 : 0.14),
                                radius: 6,
                                y: 2
                            )
                    }
                }
            }
        }
        .padding(4)
        .frame(height: height)
        .background {
            Capsule()
                .fill(colorScheme == .dark ? Color.white.opacity(0.065) : Color.black.opacity(0.055))
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.65), lineWidth: 0.9)
                )
        }
        .liquidGlassContainer(spacing: 6)
    }
}

// MARK: - LiquidGlassToggleStyle (Swelling glass knob, monochrome crispness)

struct LiquidGlassToggleStyle: ToggleStyle {
    @State private var isPressing = false
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        configuration.isOn
                            ? StudioTone.prominentFill(for: colorScheme)
                            : (colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.12))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(configuration.isOn ? 0.28 : 0.16), lineWidth: 0.9)
                    )
                    .frame(width: 44, height: 26)

                Capsule()
                    .fill(
                        isPressing
                            ? Color.white.opacity(0.6)
                            : (configuration.isOn && colorScheme == .dark ? Color(white: 0.10) : Color.white)
                    )
                    .frame(width: isPressing ? 28 : 20, height: 20)
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.7), lineWidth: 0.8)
                    )
                    .shadow(color: .black.opacity(0.20), radius: isPressing ? 5 : 2.5, y: 1)
                    .padding(3)
                    .scaleEffect(isPressing ? 1.12 : 1.0)
            }
            .animation(LiquidMotion.glassLens, value: configuration.isOn)
            .animation(LiquidMotion.glassSwell, value: isPressing)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(LiquidMotion.glassSwell) { isPressing = true }
                withAnimation(LiquidMotion.glassLens) { configuration.isOn.toggle() }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                    withAnimation(LiquidMotion.glassSwell) { isPressing = false }
                }
            }
        }
    }
}

// MARK: - LiquidGlassButtonGroup

struct LiquidGlassButtonGroup<Content: View>: View {
    var height: CGFloat = 36
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 2) {
            content()
        }
        .padding(.horizontal, 6)
        .frame(height: height)
        .liquidGlassSurface(in: Capsule(), style: .clear, interactive: true, specularIntensity: 1.05)
    }
}

// MARK: - Blur-Rise Animated Label (Signature GlassSwap transition)

struct BlurRiseText: View {
    let text: String
    var font: Font = .system(size: 13.5, weight: .medium)
    var color: Color = .secondary

    @State private var appeared = false

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .blur(radius: appeared ? 0 : 7)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 6)
            .id(text)
            .onAppear {
                appeared = false
                withAnimation(.easeOut(duration: 0.36)) {
                    appeared = true
                }
            }
            .onChange(of: text) { _, _ in
                appeared = false
                withAnimation(.easeOut(duration: 0.36)) {
                    appeared = true
                }
            }
    }
}

// MARK: - Animated Self-Drawing Checkmark (Signature glass-draw)

struct StrokeCheckmark: View {
    var size: CGFloat = 22
    var lineWidth: CGFloat = 2.6
    var color: Color = .white

    @State private var trimEnd: CGFloat = 0

    var body: some View {
        CheckmarkShape()
            .trim(from: 0, to: trimEnd)
            .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .onAppear {
                withAnimation(.timingCurve(0.65, 0, 0.35, 1, duration: 0.42).delay(0.08)) {
                    trimEnd = 1.0
                }
            }
    }

    private struct CheckmarkShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.width * 0.18, y: rect.height * 0.53))
            path.addLine(to: CGPoint(x: rect.width * 0.41, y: rect.height * 0.76))
            path.addLine(to: CGPoint(x: rect.width * 0.84, y: rect.height * 0.26))
            return path
        }
    }
}

// MARK: - Animated Acoustic Spectrum Bars (Parsing Radar & Live Playback)

struct AcousticEqualizerBars: View {
    var barCount: Int = 5
    var barWidth: CGFloat = 3
    var maxHeight: CGFloat = 24
    var spacing: CGFloat = 3.5
    var isAnimating: Bool = true
    var color: Color = .primary

    private let phaseSeeds: [Double] = [0.0, 1.3, 2.6, 0.8, 2.0, 3.1, 1.7]
    private let freqSeeds: [Double] = [3.4, 4.2, 3.8, 4.7, 3.2, 4.0, 3.6]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isAnimating)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: spacing) {
                ForEach(0..<barCount, id: \.self) { idx in
                    let phase = phaseSeeds[idx % phaseSeeds.count]
                    let freq = freqSeeds[idx % freqSeeds.count]
                    let raw = isAnimating ? (0.28 + 0.72 * (0.5 + 0.5 * sin(t * freq + phase))) : 0.25
                    // Taper outer bars slightly for natural symmetric wave
                    let centerDist = abs(Double(idx) - Double(barCount - 1) / 2.0) / max(1, Double(barCount) / 2.0)
                    let envelope = 1.0 - centerDist * 0.32
                    let h = max(4, maxHeight * CGFloat(raw * envelope))

                    Capsule()
                        .fill(color)
                        .frame(width: barWidth, height: h)
                }
            }
            .frame(height: maxHeight)
        }
    }
}

// MARK: - Minimalist Glass Badge

struct LiquidGlassBadge: View {
    let text: String
    var tint: Color? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(tint ?? .secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(
                        tint != nil
                            ? tint!.opacity(0.14)
                            : (colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06))
                    )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        tint != nil
                            ? tint!.opacity(0.28)
                            : Color.white.opacity(colorScheme == .dark ? 0.12 : 0.55),
                        lineWidth: 0.75
                    )
            )
    }
}
