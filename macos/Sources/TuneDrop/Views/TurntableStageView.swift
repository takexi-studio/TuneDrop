import SwiftUI
import AppKit

enum TurntableMode: Equatable {
    case idle
    case parsing
    case ready
    case downloading(progress: Double)
    case completed
    case playing
}

/// Scheme C Audiophile Turntable:
/// - Tilted vinyl sleeve peeking from beneath the left edge of the platter
/// - Technics SL-1200 3-row dark-beveled metallic stroboscope platter rim
/// - 64 micro-grooves + sweeping anisotropic silk reflections
/// - Classic two-tone crimson/cream vintage record label (morphing to live circular album art)
/// - Sculpted S-CURVED chrome tonearm with machined gimbal, anti-skate dial, skeletonized 3-hole headshell & golden stylus glow
/// - Concave machined circular Start/Stop disc button at bottom-left
struct TurntableView: View {
    let mode: TurntableMode
    let artworkURLString: String?
    /// Local embedded artwork extracted directly from playing audio file (MP3/M4A/FLAC) — instant, never blocked!
    var embeddedArtwork: NSImage? = nil
    /// Local file path for playing track (reads embedded cover art offline even if remote CDN fails)
    var artworkFilePath: String? = nil
    /// Optional peeking sleeve artwork tucked beneath the left edge of the platter (falls back to archival crimson sleeve)
    var peekingSleeveURLString: String? = nil
    var peekingSleeveFilePath: String? = nil
    /// 0.0 (outer edge) ... 1.0 (inner groove) — moves the S-curved tonearm in real time!
    var trackPosition: Double = 0.08
    var accentColor: Color? = nil
    var isDropHovering: Bool = false
    var diameter: CGFloat = 480
    var onPlatterTap: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var platterAngle: Double = 0
    @State private var angularVelocity: Double = 0
    @State private var isHovered: Bool = false

    private var shouldSpin: Bool {
        switch mode {
        case .parsing, .downloading, .playing: return true
        case .idle, .ready, .completed: return false
        }
    }

    private var targetSpeedDegPerSec: Double {
        switch mode {
        case .parsing: return 118
        case .downloading: return 145
        case .playing: return 86
        case .idle, .ready, .completed: return 0
        }
    }

    /// Physical tonearm sweep angle (0° parked along edge, 14°...32° sweeping across vinyl grooves with S-curve reach!)
    private var tonearmAngleDegrees: Double {
        switch mode {
        case .idle:
            return isDropHovering ? 6.0 : -4.0
        case .parsing:
            return 14.5
        case .ready, .completed, .playing:
            return 12.0 + min(max(trackPosition, 0), 1) * 18.0
        case .downloading(let p):
            return 12.0 + min(max(p, 0), 1) * 18.0
        }
    }

    private var isStylusDown: Bool {
        switch mode {
        case .parsing, .downloading, .playing: return true
        case .idle, .ready, .completed: return false
        }
    }

    var body: some View {
        GeometryReader { geo in
            let platterD = min(diameter, min(geo.size.width * 0.73, geo.size.height * 0.84))
            let platterCenterX = geo.size.width * 0.485
            let platterCenterY = geo.size.height * 0.50
            let pivotX = min(geo.size.width - 54, platterCenterX + platterD * 0.525)
            let pivotY = max(58, platterCenterY - platterD * 0.30)
            let armScale = platterD / 430.0

            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate

                ZStack {
                    // 1. Subtle embossed concentric acoustic ripples on the deck + live expanding pulses when spinning
                    embossedDeckRipples(
                        center: CGPoint(x: platterCenterX, y: platterCenterY),
                        platterD: platterD,
                        t: t
                    )

                    // 2. Scheme C signature: Tilted vintage vinyl sleeve peeking artfully from under the left platter edge!
                    peekingUnderSleeve(
                        platterCenter: CGPoint(x: platterCenterX, y: platterCenterY),
                        platterD: platterD
                    )

                    // 3. Monumental 3-Row Strobe Platter + 12" Vinyl LP + Two-Tone / Artwork Label
                    ZStack {
                        technicsStrobePlatter(diameter: platterD)

                        vinylDisc(diameter: platterD * 0.875, rotation: platterAngle)

                        // Luminous studio cutting progress arc around platter rim
                        if case .downloading(let progress) = mode {
                            Circle()
                                .trim(from: 0, to: CGFloat(max(0.03, min(progress, 1.0))))
                                .stroke(
                                    AngularGradient(
                                        colors: [
                                            Color(red: 0.98, green: 0.66, blue: 0.28).opacity(0.6),
                                            accentColor ?? Color(red: 1.0, green: 0.82, blue: 0.45),
                                            Color.white
                                        ],
                                        center: .center
                                    ),
                                    style: StrokeStyle(lineWidth: 4.0, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .frame(width: platterD * 0.985, height: platterD * 0.985)
                                .shadow(color: Color(red: 1.0, green: 0.78, blue: 0.40).opacity(0.70), radius: 9)
                                .animation(.easeOut(duration: 0.22), value: progress)
                        }

                        // Rotating optical scan ring while parsing
                        if mode == .parsing {
                            let sweep = (t * 165).truncatingRemainder(dividingBy: 360)
                            Circle()
                                .strokeBorder(
                                    AngularGradient(
                                        colors: [
                                            Color.white.opacity(0.95),
                                            Color(red: 0.98, green: 0.80, blue: 0.52).opacity(0.85),
                                            Color.clear,
                                            Color.clear,
                                            Color(red: 0.62, green: 0.82, blue: 1.0).opacity(0.75),
                                            Color.white.opacity(0.95)
                                        ],
                                        center: .center,
                                        angle: .degrees(sweep)
                                    ),
                                    lineWidth: 2.8
                                )
                                .frame(width: platterD * 0.985, height: platterD * 0.985)
                                .blur(radius: 0.4)
                        }

                        // Completion glass checkmark right over the spindle
                        if mode == .completed {
                            ZStack {
                                Circle()
                                    .fill(Color.black.opacity(0.45))
                                    .frame(width: platterD * 0.35, height: platterD * 0.35)
                                Circle()
                                    .fill(Color.white.opacity(0.18))
                                    .frame(width: 68, height: 68)
                                    .liquidGlassSurface(in: Circle(), style: .clear, interactive: false, specularIntensity: 1.4)
                                StrokeCheckmark(size: 30, lineWidth: 3.2, color: .white)
                            }
                            .transition(.scale(scale: 0.65).combined(with: .opacity))
                        }
                    }
                    .position(x: platterCenterX, y: platterCenterY)
                    .contentShape(Circle())
                    .onTapGesture { onPlatterTap?() }
                    .onHover { isHovered = $0 }
                    .scaleEffect(isDropHovering ? 1.026 : (isHovered && mode == .idle ? 1.007 : 1.0))
                    .animation(LiquidMotion.glassSwell, value: isDropHovering)
                    .animation(LiquidMotion.glassSwell, value: isHovered)

                    // 4. Sculpted S-Curved Audiophile Tonearm Assembly (Scheme C Signature!)
                    sCurvedTonearmAssembly(scale: armScale)
                        .position(x: pivotX, y: pivotY)

                    // 5. Machined Concave Circular Power / Start-Stop Button (Bottom-Left, Scheme D Signature!)
                    concavePowerButton
                        .position(x: 42, y: geo.size.height - 34)
                }
                .onChange(of: timeline.date) { oldDate, newDate in
                    let dt = min(max(newDate.timeIntervalSince(oldDate), 0), 0.05)
                    let target = targetSpeedDegPerSec
                    let accelRate: Double = target > angularVelocity ? 3.4 : 2.1
                    angularVelocity += (target - angularVelocity) * min(1.0, dt * accelRate)
                    if abs(angularVelocity) < 0.25 && target == 0 {
                        angularVelocity = 0
                    }
                    if angularVelocity > 0.01 {
                        platterAngle = (platterAngle + angularVelocity * dt).truncatingRemainder(dividingBy: 360.0)
                    }
                }
            }
        }
    }

    // MARK: - Subtle Embossed Concentric Deck Ripples + Live Acoustic Waves

    private func embossedDeckRipples(center: CGPoint, platterD: CGFloat, t: Double) -> some View {
        ZStack {
            // Permanent subtle sculptural acoustic rings like Scheme C's brushed deck
            ForEach(0..<3, id: \.self) { i in
                let d = platterD * (1.14 + CGFloat(i) * 0.16)
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.06 : 0.48),
                                Color.black.opacity(colorScheme == .dark ? 0.18 : 0.045)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2.0
                    )
                    .frame(width: d, height: d)
                    .position(center)
            }

            // Live expanding pulses when parsing / downloading / playing
            if shouldSpin {
                ForEach(0..<3, id: \.self) { idx in
                    let cycle = ((t * (mode == .parsing ? 0.55 : 0.30)) + Double(idx) / 3.0)
                        .truncatingRemainder(dividingBy: 1.0)
                    let scale = 0.96 + cycle * 0.65
                    let alpha = sin(cycle * .pi) * (colorScheme == .dark ? 0.24 : 0.28)
                    Circle()
                        .strokeBorder(
                            (accentColor ?? Color(red: 0.78, green: 0.28, blue: 0.24)).opacity(alpha),
                            lineWidth: 1.5
                        )
                        .frame(width: platterD, height: platterD)
                        .scaleEffect(scale)
                        .position(center)
                }
            }
        }
    }

    // MARK: - Scheme C Peeking Tilted Vinyl Sleeve Under Left Platter Edge

    private func peekingUnderSleeve(platterCenter: CGPoint, platterD: CGFloat) -> some View {
        let sleeveSide = platterD * 0.56
        let sleeveShape = RoundedRectangle(cornerRadius: 6, style: .continuous)

        return ZStack {
            sleeveShape
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.68, green: 0.21, blue: 0.19),
                            Color(red: 0.52, green: 0.14, blue: 0.13)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            let sleeveURL = peekingSleeveURLString ?? artworkURLString
            let sleevePath = peekingSleeveFilePath ?? artworkFilePath
            if embeddedArtwork != nil || (sleevePath != nil && !(sleevePath?.isEmpty ?? true)) || (sleeveURL != nil && !(sleeveURL?.isEmpty ?? true)) {
                StudioArtworkImage(urlString: sleeveURL, embeddedImage: embeddedArtwork, localFilePath: sleevePath) {
                    Color.clear
                }
                .frame(width: sleeveSide, height: sleeveSide)
                .clipped()
            }

            // Cardboard paper edge wear & spine highlight
            sleeveShape
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.32), Color.black.opacity(0.24)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.1
                )
        }
        .frame(width: sleeveSide, height: sleeveSide)
        .clipShape(sleeveShape)
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.50 : 0.24), radius: 14, x: -4, y: 8)
        .rotationEffect(.degrees(isDropHovering ? -13.0 : -11.0))
        .position(
            x: platterCenter.x - platterD * 0.255,
            y: platterCenter.y + platterD * 0.040
        )
        .animation(LiquidMotion.glassSwell, value: isDropHovering)
    }

    // MARK: - Technics SL-1200 3-Row Metallic Stroboscope Platter

    private func technicsStrobePlatter(diameter: CGFloat) -> some View {
        ZStack {
            // Deep platter base drop shadow
            Circle()
                .fill(Color.black.opacity(colorScheme == .dark ? 0.72 : 0.28))
                .frame(width: diameter + 10, height: diameter + 10)
                .blur(radius: 9)
                .offset(x: 2, y: 6)

            // Outer polished brushed steel bevel
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.95), Color(white: 0.56), Color(white: 0.84)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: diameter, height: diameter)

            // Dark anodized beveled stroboscope track band
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(white: 0.14), Color(white: 0.24), Color(white: 0.12)],
                        center: .center,
                        startRadius: diameter * 0.43,
                        endRadius: diameter * 0.495
                    )
                )
                .frame(width: diameter * 0.982, height: diameter * 0.982)

            // 3 Concentric Stepped Rows of Gleaming Metallic Strobe Dots (Scheme C!)
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let rotRad = platterAngle * .pi / 180.0

                let rows: [(radiusFrac: CGFloat, count: Int, dotSize: CGFloat, alpha: Double)] = [
                    (0.478, 120, 1.9, 0.78), // outer fine silver row
                    (0.464, 96,  3.2, 0.92), // center bold gleaming silver row
                    (0.450, 120, 1.7, 0.65)  // inner fine silver row
                ]

                for row in rows {
                    let r = size.width * row.radiusFrac
                    for i in 0..<row.count {
                        let a = (Double(i) / Double(row.count)) * .pi * 2.0 + rotRad
                        let x = center.x + CGFloat(cos(a)) * r
                        let y = center.y + CGFloat(sin(a)) * r
                        let rect = CGRect(x: x - row.dotSize / 2, y: y - row.dotSize / 2, width: row.dotSize, height: row.dotSize)
                        ctx.fill(Path(ellipseIn: rect), with: .color(Color(white: 0.92).opacity(row.alpha)))
                    }
                }
            }
            .frame(width: diameter, height: diameter)

            // Inner machined silver lip separating strobe band from vinyl LP
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.85), Color(white: 0.35), Color.white.opacity(0.65)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.2
                )
                .frame(width: diameter * 0.888, height: diameter * 0.888)
        }
    }

    // MARK: - Deep Glossy 12" Vinyl LP + Classic Two-Tone Terracotta/Cream Label

    private func vinylDisc(diameter: CGFloat, rotation: Double) -> some View {
        ZStack {
            // Deep obsidian pressed vinyl base
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.11, green: 0.115, blue: 0.125),
                            Color(red: 0.048, green: 0.050, blue: 0.058),
                            Color(red: 0.085, green: 0.088, blue: 0.098),
                            Color(red: 0.032, green: 0.034, blue: 0.040)
                        ],
                        center: .center,
                        startRadius: diameter * 0.16,
                        endRadius: diameter * 0.50
                    )
                )
                .frame(width: diameter, height: diameter)

            // 64 precision micro-grooves with realistic LP track gaps
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let minR = size.width * 0.205
                let maxR = size.width * 0.488
                let grooveCount = 64

                for i in 0..<grooveCount {
                    let frac = CGFloat(i) / CGFloat(grooveCount - 1)
                    let r = minR + frac * (maxR - minR)
                    let isBandGap = (i == 14 || i == 32 || i == 48 || i == 59)
                    let alpha: Double = isBandGap ? 0.22 : (i % 2 == 0 ? 0.085 : 0.035)
                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    ctx.stroke(
                        Path(ellipseIn: rect),
                        with: .color(Color.white.opacity(alpha)),
                        lineWidth: isBandGap ? 1.2 : 0.68
                    )
                }
            }
            .frame(width: diameter, height: diameter)

            // Wide dramatic anisotropic butterfly light sheen across grooves (Scheme C richness!)
            let shimmer = sin(rotation * .pi / 90.0) * 3.0
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            .clear,
                            Color.white.opacity(0.03),
                            Color.white.opacity(0.28),
                            Color.white.opacity(0.06),
                            .clear,
                            .clear,
                            Color.white.opacity(0.03),
                            Color.white.opacity(0.24),
                            Color.white.opacity(0.05),
                            .clear
                        ],
                        center: .center,
                        angle: .degrees(-40 + shimmer)
                    )
                )
                .frame(width: diameter * 0.98, height: diameter * 0.98)
                .blendMode(.plusLighter)

            // Center Record Label (Rotates physically with the platter — displays playing song's cover art!)
            ZStack {
                let hasTrackCover = embeddedArtwork != nil
                    || (artworkFilePath != nil && !(artworkFilePath?.isEmpty ?? true))
                    || (artworkURLString != nil && !(artworkURLString?.isEmpty ?? true))
                let labelSize = diameter * (hasTrackCover ? 0.44 : 0.375)

                if hasTrackCover {
                    StudioArtworkImage(urlString: artworkURLString, embeddedImage: embeddedArtwork, localFilePath: artworkFilePath) {
                        vintageTwoToneLabel(size: labelSize)
                    }
                    .frame(width: labelSize, height: labelSize)
                    .clipShape(Circle())
                } else {
                    vintageTwoToneLabel(size: labelSize)
                }

                // Embossed vinyl pressing ring
                Circle()
                    .strokeBorder(Color.black.opacity(0.32), lineWidth: 1.3)
                    .frame(width: labelSize, height: labelSize)

                Circle()
                    .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.85)
                    .frame(width: labelSize * 0.56, height: labelSize * 0.56)
            }
            .rotationEffect(.degrees(rotation))

            // Machined Stainless Steel Center Spindle Cap
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white, Color(white: 0.70), Color(white: 0.34)],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: 10
                    )
                )
                .frame(width: 15, height: 15)
                .overlay(Circle().strokeBorder(Color.black.opacity(0.45), lineWidth: 0.9))
                .shadow(color: .black.opacity(0.55), radius: 2.5, y: 1.2)
        }
    }

    /// Scheme C's signature vintage two-tone terracotta-crimson + archival cream LP center label
    private func vintageTwoToneLabel(size: CGFloat) -> some View {
        ZStack {
            // Lower half: warm vintage cream
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.955, green: 0.922, blue: 0.840), Color(red: 0.905, green: 0.865, blue: 0.775)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Upper half: warm terracotta crimson
            VStack(spacing: 0) {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.67, green: 0.24, blue: 0.22), Color(red: 0.58, green: 0.19, blue: 0.18)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: size * 0.50)
                Spacer(minLength: 0)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())

            // Delicate vintage label double border & typography
            Circle()
                .strokeBorder(Color(red: 0.94, green: 0.89, blue: 0.78).opacity(0.65), lineWidth: 0.9)
                .padding(5)

            VStack(spacing: 0) {
                Circle()
                    .strokeBorder(Color(red: 0.96, green: 0.92, blue: 0.83).opacity(0.85), lineWidth: 1.0)
                    .frame(width: size * 0.14, height: size * 0.14)
                    .overlay(
                        Image(systemName: "waveform")
                            .font(.system(size: max(6, size * 0.065), weight: .semibold))
                            .foregroundStyle(Color(red: 0.96, green: 0.92, blue: 0.83))
                    )
                    .padding(.top, size * 0.10)

                Text("TUNEDROP")
                    .font(.system(size: max(8.5, size * 0.088), weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(Color(red: 0.97, green: 0.94, blue: 0.88))
                    .padding(.top, size * 0.04)

                Spacer()

                Rectangle()
                    .fill(Color(red: 0.45, green: 0.36, blue: 0.28).opacity(0.28))
                    .frame(width: size * 0.62, height: 0.7)
                    .padding(.bottom, size * 0.05)

                Text("33⅓ RPM · STEREO")
                    .font(.system(size: max(7, size * 0.060), weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(Color(white: 0.26))

                Text("SIDE A · HI-FI")
                    .font(.system(size: max(6, size * 0.048), weight: .medium, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(Color(white: 0.44))
                    .padding(.top, 2)
                    .padding(.bottom, size * 0.12)
            }
            .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
    }

    // MARK: - Scheme C Sculpted S-Curved Audiophile Tonearm Assembly

    private func sCurvedTonearmAssembly(scale s: CGFloat) -> some View {
        let shadowOffset: CGFloat = isStylusDown ? 4 : 13
        let shadowBlur: CGFloat = isStylusDown ? 4 : 11

        // S-curve wand geometry (local coords centered at gimbal pivot 0,0)
        // Extends slightly upward into counterweight (-50s), sweeps smoothly down & inward to headshell (-44s, 236s)
        let tipX: CGFloat = -44 * s
        let tipY: CGFloat = 236 * s

        return ZStack {
            // 1. Stationary Machined Circular Gimbal Base Plate + Anti-Skate Knurled Dial (Scheme C!)
            ZStack {
                // Outer recessed machined base ring
                Circle()
                    .fill(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color(white: 0.26), Color(white: 0.12)]
                                : [Color(white: 0.90), Color(white: 0.68)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 96 * s, height: 96 * s)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1.1))
                    .shadow(color: .black.opacity(0.22), radius: 9, y: 4)

                // Dark inner recessed well
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(white: 0.30), Color(white: 0.16)],
                            center: .center,
                            startRadius: 4,
                            endRadius: 42 * s
                        )
                    )
                    .frame(width: 80 * s, height: 80 * s)

                // Precision silver inner collar
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.85), Color(white: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 2.0 * s
                    )
                    .frame(width: 66 * s, height: 66 * s)

                // Anti-skate black knurled dial on right side of gimbal base
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.28), Color(white: 0.08)], center: .topLeading, startRadius: 1, endRadius: 12 * s))
                    .frame(width: 22 * s, height: 22 * s)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8))
                    .overlay(
                        Rectangle().fill(Color.white.opacity(0.75)).frame(width: 1.5, height: 6 * s).offset(y: -4 * s)
                    )
                    .offset(x: 34 * s, y: 8 * s)

                // Tonearm cueing lever arc
                Capsule()
                    .fill(LinearGradient(colors: [Color(white: 0.86), Color(white: 0.45)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 4 * s, height: 26 * s)
                    .rotationEffect(.degrees(38))
                    .offset(x: 24 * s, y: 28 * s)
            }

            // 2. Rotating S-Curved Chrome Tonearm + Counterweight + Skeletonized Headshell + Warm Stylus Glow
            ZStack {
                // Rear cylindrical calibrated knurled counterweight (angled along upper axis)
                ZStack {
                    RoundedRectangle(cornerRadius: 5 * s, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.86), Color(white: 0.42), Color(white: 0.70)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 24 * s, height: 34 * s)
                        .overlay(
                            Rectangle().fill(Color.black.opacity(0.55)).frame(height: 5 * s).offset(y: 6 * s)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5 * s, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.4), lineWidth: 0.8)
                        )
                }
                .rotationEffect(.degrees(12))
                .offset(x: 11 * s, y: -50 * s)

                // Sculpted S-Curved Chrome Tonearm Tube
                SCurvedWandShape(scale: s)
                    .stroke(
                        LinearGradient(
                            colors: [Color(white: 0.36), Color(white: 0.94), Color(white: 0.52)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 8.5 * s, lineCap: .round, lineJoin: .round)
                    )

                // Crisp chrome specular center glint running along the S-curve
                SCurvedWandShape(scale: s)
                    .stroke(
                        Color.white.opacity(0.72),
                        style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round, lineJoin: .round)
                    )
                    .offset(x: -1.4 * s, y: -0.6 * s)

                // Gimbal Yoke Bridge right over pivot (0, 0)
                RoundedRectangle(cornerRadius: 4 * s)
                    .fill(
                        LinearGradient(
                            colors: [Color(white: 0.92), Color(white: 0.56), Color(white: 0.78)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44 * s, height: 15 * s)
                    .overlay(RoundedRectangle(cornerRadius: 4 * s).strokeBorder(Color.white.opacity(0.5), lineWidth: 0.8))
                    .rotationEffect(.degrees(12))

                Circle()
                    .fill(RadialGradient(colors: [Color.white, Color(white: 0.48)], center: .topLeading, startRadius: 1, endRadius: 9 * s))
                    .frame(width: 14 * s, height: 14 * s)

                // Warm golden-amber pinpoint stylus glow on vinyl grooves when needle is down (Scheme C magic!)
                if isStylusDown {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.92, blue: 0.68).opacity(0.95),
                                    Color(red: 1.0, green: 0.68, blue: 0.25).opacity(0.55),
                                    Color.clear
                                ],
                                center: .center,
                                startRadius: 1,
                                endRadius: 22 * s
                            )
                        )
                        .frame(width: 44 * s, height: 44 * s)
                        .offset(x: tipX - 18 * s, y: tipY + 26 * s)
                        .blendMode(.plusLighter)
                        .transition(.opacity)
                }

                // Skeletonized 3-Hole Brushed-Metal Audiophile Headshell + Chrome Finger Lift
                ZStack {
                    // Coupling nut ring joining wand to headshell
                    RoundedRectangle(cornerRadius: 2 * s)
                        .fill(Color(white: 0.22))
                        .frame(width: 12 * s, height: 7 * s)
                        .offset(y: -22 * s)

                    // Tapered brushed titanium headshell body
                    RoundedRectangle(cornerRadius: 4.5 * s, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.88), Color(white: 0.56), Color(white: 0.74)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 21 * s, height: 42 * s)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4.5 * s, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.55), lineWidth: 0.85)
                        )
                        // Iconic 3-hole audiophile skeleton cutouts
                        .overlay(
                            VStack(spacing: 4.5 * s) {
                                Capsule().fill(Color(white: 0.16)).frame(width: 9 * s, height: 4.5 * s)
                                Capsule().fill(Color(white: 0.16)).frame(width: 9 * s, height: 4.5 * s)
                                Circle().fill(Color(white: 0.16)).frame(width: 5 * s, height: 5 * s)
                            }
                            .offset(y: -2 * s)
                        )

                    // Tiny warm stylus pin tip peeking out bottom
                    Circle()
                        .fill(isStylusDown ? Color(red: 1.0, green: 0.88, blue: 0.55) : Color(white: 0.35))
                        .frame(width: 4.5 * s, height: 4.5 * s)
                        .offset(y: 17 * s)

                    // Curved chrome finger-lift handle
                    Capsule()
                        .fill(LinearGradient(colors: [Color.white, Color(white: 0.58)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 18 * s, height: 3 * s)
                        .rotationEffect(.degrees(14))
                        .offset(x: 15 * s, y: 12 * s)
                }
                .rotationEffect(.degrees(38))
                .offset(x: tipX - 6 * s, y: tipY + 12 * s)
            }
            .shadow(
                color: Color.black.opacity(isStylusDown ? 0.42 : 0.24),
                radius: shadowBlur,
                x: shadowOffset * 0.6,
                y: shadowOffset
            )
            .rotationEffect(.degrees(tonearmAngleDegrees), anchor: .center)
            .animation(.spring(response: 0.78, dampingFraction: 0.74), value: tonearmAngleDegrees)
            .animation(.easeInOut(duration: 0.28), value: isStylusDown)
        }
        .frame(width: 2, height: 2)
    }

    // MARK: - Machined Concave Circular Power / Play Disc (Scheme D bottom-left signature!)

    private var concavePowerButton: some View {
        Button {
            onPlatterTap?()
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color(white: 0.16), Color(white: 0.30)]
                                : [Color(white: 0.76), Color(white: 0.96)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 38, height: 38)
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.50 : 0.18), radius: 6, y: 3)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: colorScheme == .dark
                                ? [Color(white: 0.22), Color(white: 0.11)]
                                : [Color(white: 0.95), Color(white: 0.80)],
                            center: .bottomTrailing,
                            startRadius: 2,
                            endRadius: 19
                        )
                    )
                    .frame(width: 31, height: 31)
                    .overlay(Circle().strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.20 : 0.85), lineWidth: 0.9))

                // Warm amber LED dot at top of concave disc (glows emerald when spinning)
                Circle()
                    .fill(shouldSpin ? Color(red: 0.22, green: 0.85, blue: 0.48) : Color(red: 0.96, green: 0.62, blue: 0.24))
                    .frame(width: 5, height: 5)
                    .shadow(
                        color: (shouldSpin ? Color(red: 0.22, green: 0.85, blue: 0.48) : Color(red: 0.96, green: 0.62, blue: 0.24)).opacity(0.9),
                        radius: shouldSpin ? 5 : 2.5
                    )
                    .offset(y: -8)
            }
        }
        .buttonStyle(.plain)
        .help(shouldSpin ? L10n.t("停转唱盘", "Stop Platter") : L10n.t("启动唱盘 / 试听", "Spin Platter / Play"))
    }
}

/// Smooth S-curved Technics-style tonearm wand path anchored at gimbal pivot (0, 0)
private struct SCurvedWandShape: Shape {
    let scale: CGFloat

    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let s = scale

        var p = Path()
        // Rear stub running into counterweight
        p.move(to: CGPoint(x: cx + 9 * s, y: cy - 42 * s))
        // Through gimbal pivot
        p.addLine(to: CGPoint(x: cx, y: cy))
        // Graceful S-curve sweeping downward and curving inward to the left onto the vinyl record
        p.addCurve(
            to: CGPoint(x: cx - 44 * s, y: cy + 236 * s),
            control1: CGPoint(x: cx - 18 * s, y: cy + 92 * s),
            control2: CGPoint(x: cx + 16 * s, y: cy + 178 * s)
        )
        return p
    }
}
