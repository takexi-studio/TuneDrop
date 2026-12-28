import Foundation
import AppKit
import CoreGraphics

// Free-Form Floating Vinyl Turntable & S-Curved Chrome Tonearm Icon Renderer (1024x1024)
// Zero square plate / zero camera look — pure floating 12" vinyl LP + gleaming S-tonearm on transparent background!

func drawFloatingTurntableIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    defer { image.unlockFocus() }

    guard let ctx = NSGraphicsContext.current?.cgContext else { return image }
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))

    let s = size / 1024.0
    let cs = CGColorSpaceCreateDeviceRGB()

    // Coordinates in CoreGraphics Y-up (0,0 = bottom-left, 1024,1024 = top-right)
    let cx: CGFloat = 458 * s
    let cy: CGFloat = 486 * s
    let platterR: CGFloat = 414 * s
    let vinylR: CGFloat = 368 * s
    let labelR: CGFloat = 148 * s

    let pivotX: CGFloat = 824 * s
    let pivotY: CGFloat = 742 * s

    // MARK: 1. Grounded Floating Drop Shadow beneath the Round Platter
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -26 * s),
        blur: 40 * s,
        color: NSColor(white: 0, alpha: 0.44).cgColor
    )
    ctx.addEllipse(in: CGRect(x: cx - platterR, y: cy - platterR, width: platterR * 2, height: platterR * 2))
    ctx.setFillColor(NSColor(white: 0.14, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // MARK: 2. Machined Brushed-Silver & Dark Stroboscope Platter Rim
    // Outer polished chrome bevel
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: cx - platterR, y: cy - platterR, width: platterR * 2, height: platterR * 2))
    ctx.clip()
    let bevelColors = [
        NSColor(white: 0.96, alpha: 1).cgColor,
        NSColor(white: 0.62, alpha: 1).cgColor,
        NSColor(white: 0.86, alpha: 1).cgColor,
        NSColor(white: 0.42, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bevelColors, locations: [0, 0.38, 0.72, 1]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: cx - platterR, y: cy + platterR),
            end: CGPoint(x: cx + platterR, y: cy - platterR),
            options: []
        )
    }
    ctx.restoreGState()

    // Dark anodized beveled stroboscope band
    let strobeOuterR = platterR * 0.972
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: cx - strobeOuterR, y: cy - strobeOuterR, width: strobeOuterR * 2, height: strobeOuterR * 2))
    ctx.clip()
    let strobeColors = [
        NSColor(white: 0.13, alpha: 1).cgColor,
        NSColor(white: 0.25, alpha: 1).cgColor,
        NSColor(white: 0.10, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: strobeColors, locations: [0, 0.55, 1]) {
        ctx.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: cx, y: cy),
            startRadius: vinylR * 0.98,
            endCenter: CGPoint(x: cx, y: cy),
            endRadius: strobeOuterR,
            options: []
        )
    }
    ctx.restoreGState()

    // Gleaming 2-row Technics metallic strobe dots (crisp even at small Dock sizes!)
    let strobeRows: [(r: CGFloat, count: Int, dotR: CGFloat, alpha: CGFloat)] = [
        (platterR * 0.946, 84, 3.0 * s, 0.72),
        (platterR * 0.922, 68, 5.2 * s, 0.92)
    ]
    for row in strobeRows {
        ctx.setFillColor(NSColor(white: 0.94, alpha: row.alpha).cgColor)
        for i in 0..<row.count {
            let a = (CGFloat(i) / CGFloat(row.count)) * .pi * 2.0
            let dx = cx + cos(a) * row.r
            let dy = cy + sin(a) * row.r
            ctx.fillEllipse(in: CGRect(x: dx - row.dotR, y: dy - row.dotR, width: row.dotR * 2, height: row.dotR * 2))
        }
    }

    // Inner bright silver lip separating strobe rim from black vinyl LP
    let lipR = vinylR + 3.5 * s
    ctx.setStrokeColor(NSColor(white: 0.88, alpha: 0.78).cgColor)
    ctx.setLineWidth(4.5 * s)
    ctx.strokeEllipse(in: CGRect(x: cx - lipR, y: cy - lipR, width: lipR * 2, height: lipR * 2))

    // MARK: 3. Deep Glossy Obsidian 12" Vinyl LP + Micro-Grooves + Butterfly Light Sheen
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: cx - vinylR, y: cy - vinylR, width: vinylR * 2, height: vinylR * 2))
    ctx.clip()

    let vinylColors = [
        NSColor(calibratedRed: 0.14, green: 0.145, blue: 0.16, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.045, green: 0.048, blue: 0.056, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.10, green: 0.105, blue: 0.118, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.03, green: 0.032, blue: 0.038, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: vinylColors, locations: [0, 0.36, 0.70, 1.0]) {
        ctx.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: cx, y: cy),
            startRadius: labelR * 0.9,
            endCenter: CGPoint(x: cx, y: cy),
            endRadius: vinylR,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    // 48 precision micro-grooves + realistic LP track band gaps
    let minGrooveR = labelR + 18 * s
    let maxGrooveR = vinylR - 10 * s
    let grooveCount = 48
    for i in 0..<grooveCount {
        let frac = CGFloat(i) / CGFloat(grooveCount - 1)
        let gr = minGrooveR + frac * (maxGrooveR - minGrooveR)
        let isBandGap = (i == 13 || i == 27 || i == 39)
        let alpha: CGFloat = isBandGap ? 0.28 : (i % 2 == 0 ? 0.11 : 0.045)
        ctx.setStrokeColor(NSColor(white: 1.0, alpha: alpha).cgColor)
        ctx.setLineWidth((isBandGap ? 2.6 : 1.4) * s)
        ctx.strokeEllipse(in: CGRect(x: cx - gr, y: cy - gr, width: gr * 2, height: gr * 2))
    }

    // Dramatic diagonal anisotropic butterfly silk sheen across the grooves (2 opposing light cones!)
    func drawSheenWedge(centerAngleDeg: CGFloat, spreadDeg: CGFloat, peakAlpha: CGFloat) {
        let steps = 28
        for i in 0..<steps {
            let u = (CGFloat(i) / CGFloat(steps - 1)) * 2.0 - 1.0 // -1 .. +1
            let nextU = (CGFloat(i + 1) / CGFloat(steps - 1)) * 2.0 - 1.0
            let intensity = pow(max(0, cos(u * .pi * 0.5)), 2.2) * peakAlpha
            let a1 = (centerAngleDeg + u * spreadDeg) * .pi / 180.0
            let a2 = (centerAngleDeg + nextU * spreadDeg) * .pi / 180.0
            ctx.beginPath()
            ctx.move(to: CGPoint(x: cx, y: cy))
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: vinylR * 1.02, startAngle: a1, endAngle: a2, clockwise: false)
            ctx.closePath()
            ctx.setFillColor(NSColor(white: 1.0, alpha: intensity).cgColor)
            ctx.fillPath()
        }
    }
    ctx.setBlendMode(.screen)
    drawSheenWedge(centerAngleDeg: 132, spreadDeg: 34, peakAlpha: 0.30)
    drawSheenWedge(centerAngleDeg: -48, spreadDeg: 32, peakAlpha: 0.24)
    ctx.setBlendMode(.normal)
    ctx.restoreGState()

    // MARK: 4. Classic Two-Tone Terracotta-Crimson & Archival Cream Center Label + Steel Spindle
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: cx - labelR, y: cy - labelR, width: labelR * 2, height: labelR * 2))
    ctx.clip()

    // Lower warm archival cream half
    let creamColors = [
        NSColor(calibratedRed: 0.97, green: 0.935, blue: 0.855, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.895, green: 0.845, blue: 0.745, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: creamColors, locations: [0, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: cx, y: cy + labelR), end: CGPoint(x: cx, y: cy - labelR), options: [])
    }

    // Upper rich terracotta-crimson half (Y-up: cy .. cy + labelR is TOP half!)
    ctx.saveGState()
    ctx.clip(to: CGRect(x: cx - labelR, y: cy, width: labelR * 2, height: labelR))
    let redColors = [
        NSColor(calibratedRed: 0.74, green: 0.25, blue: 0.22, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.59, green: 0.17, blue: 0.16, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: redColors, locations: [0, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: cx, y: cy + labelR), end: CGPoint(x: cx, y: cy), options: [])
    }
    ctx.restoreGState()

    // Fine vintage double gold/cream inner border ring
    let innerBorderR = labelR - 11 * s
    ctx.setStrokeColor(NSColor(calibratedRed: 0.96, green: 0.91, blue: 0.80, alpha: 0.68).cgColor)
    ctx.setLineWidth(2.4 * s)
    ctx.strokeEllipse(in: CGRect(x: cx - innerBorderR, y: cy - innerBorderR, width: innerBorderR * 2, height: innerBorderR * 2))

    // Embossed inner vinyl pressing ring
    let pressR = labelR * 0.56
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.25).cgColor)
    ctx.setLineWidth(2.0 * s)
    ctx.strokeEllipse(in: CGRect(x: cx - pressR, y: cy - pressR, width: pressR * 2, height: pressR * 2))

    // Minimal geometric 5-bar soundwave emblem in upper crimson half (clean, zero text!)
    let emY = cy + labelR * 0.44
    let emBars: [CGFloat] = [0.42, 0.78, 1.0, 0.72, 0.42]
    let barW: CGFloat = 7.5 * s
    let barGap: CGFloat = 14.5 * s
    ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.94, blue: 0.86, alpha: 0.92).cgColor)
    for (idx, hFrac) in emBars.enumerated() {
        let bx = cx + CGFloat(idx - 2) * barGap - barW / 2
        let bh = 44 * s * hFrac
        let rect = CGRect(x: bx, y: emY - bh / 2, width: barW, height: bh)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: barW / 2, cornerHeight: barW / 2, transform: nil))
        ctx.fillPath()
    }

    // Subtle crisp dark acoustic accent bar in lower cream half
    ctx.setFillColor(NSColor(white: 0.22, alpha: 0.28).cgColor)
    let ruleRect = CGRect(x: cx - 56 * s, y: cy - labelR * 0.36, width: 112 * s, height: 3.5 * s)
    ctx.fill(ruleRect)

    ctx.restoreGState()

    // Dark outer edge ring of paper label
    ctx.setStrokeColor(NSColor(white: 0, alpha: 0.38).cgColor)
    ctx.setLineWidth(3.0 * s)
    ctx.strokeEllipse(in: CGRect(x: cx - labelR, y: cy - labelR, width: labelR * 2, height: labelR * 2))

    // Machined Stainless Steel Center Spindle Pin
    let spindleR: CGFloat = 22 * s
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4 * s), blur: 7 * s, color: NSColor(white: 0, alpha: 0.55).cgColor)
    ctx.addEllipse(in: CGRect(x: cx - spindleR, y: cy - spindleR, width: spindleR * 2, height: spindleR * 2))
    ctx.clip()
    let spColors = [
        NSColor.white.cgColor,
        NSColor(white: 0.72, alpha: 1).cgColor,
        NSColor(white: 0.32, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: spColors, locations: [0, 0.52, 1]) {
        ctx.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: cx - 6 * s, y: cy + 7 * s),
            startRadius: 1 * s,
            endCenter: CGPoint(x: cx, y: cy),
            endRadius: spindleR,
            options: []
        )
    }
    ctx.restoreGState()
    ctx.setStrokeColor(NSColor(white: 0, alpha: 0.45).cgColor)
    ctx.setLineWidth(2.2 * s)
    ctx.strokeEllipse(in: CGRect(x: cx - spindleR, y: cy - spindleR, width: spindleR * 2, height: spindleR * 2))

    // MARK: 5. Sculpted Machined Gimbal Base (Top-Right, floating cleanly!)
    let gimbalOuterR: CGFloat = 104 * s
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 2 * s, height: -18 * s), blur: 28 * s, color: NSColor(white: 0, alpha: 0.42).cgColor)
    ctx.addEllipse(in: CGRect(x: pivotX - gimbalOuterR, y: pivotY - gimbalOuterR, width: gimbalOuterR * 2, height: gimbalOuterR * 2))
    ctx.setFillColor(NSColor(white: 0.80, alpha: 1).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Brushed chrome gimbal ring
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: pivotX - gimbalOuterR, y: pivotY - gimbalOuterR, width: gimbalOuterR * 2, height: gimbalOuterR * 2))
    ctx.clip()
    let gimColors = [
        NSColor(white: 0.96, alpha: 1).cgColor,
        NSColor(white: 0.66, alpha: 1).cgColor,
        NSColor(white: 0.88, alpha: 1).cgColor,
        NSColor(white: 0.52, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: gimColors, locations: [0, 0.45, 0.78, 1]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: pivotX - gimbalOuterR, y: pivotY + gimbalOuterR),
            end: CGPoint(x: pivotX + gimbalOuterR, y: pivotY - gimbalOuterR),
            options: []
        )
    }
    ctx.restoreGState()
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.72).cgColor)
    ctx.setLineWidth(3.0 * s)
    ctx.strokeEllipse(in: CGRect(x: pivotX - gimbalOuterR + 1.5 * s, y: pivotY - gimbalOuterR + 1.5 * s, width: (gimbalOuterR - 1.5 * s) * 2, height: (gimbalOuterR - 1.5 * s) * 2))

    // Recessed dark gimbal well
    let wellR: CGFloat = 82 * s
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: pivotX - wellR, y: pivotY - wellR, width: wellR * 2, height: wellR * 2))
    ctx.clip()
    let wellColors = [NSColor(white: 0.34, alpha: 1).cgColor, NSColor(white: 0.14, alpha: 1).cgColor] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: wellColors, locations: [0, 1]) {
        ctx.drawRadialGradient(grad, startCenter: CGPoint(x: pivotX, y: pivotY), startRadius: 6 * s, endCenter: CGPoint(x: pivotX, y: pivotY), endRadius: wellR, options: [])
    }
    ctx.restoreGState()

    // Inner bright chrome collar
    let collarR: CGFloat = 64 * s
    ctx.setStrokeColor(NSColor(white: 0.86, alpha: 0.90).cgColor)
    ctx.setLineWidth(5.5 * s)
    ctx.strokeEllipse(in: CGRect(x: pivotX - collarR, y: pivotY - collarR, width: collarR * 2, height: collarR * 2))

    // Anti-skate black knurled dial on right of gimbal
    let dialX = pivotX + 70 * s
    let dialY = pivotY - 18 * s
    let dialR: CGFloat = 24 * s
    ctx.setFillColor(NSColor(white: 0.14, alpha: 1).cgColor)
    ctx.fillEllipse(in: CGRect(x: dialX - dialR, y: dialY - dialR, width: dialR * 2, height: dialR * 2))
    ctx.setStrokeColor(NSColor(white: 0.82, alpha: 0.65).cgColor)
    ctx.setLineWidth(2.4 * s)
    ctx.strokeEllipse(in: CGRect(x: dialX - dialR, y: dialY - dialR, width: dialR * 2, height: dialR * 2))
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fill(CGRect(x: dialX - 2 * s, y: dialY + 4 * s, width: 4 * s, height: 14 * s))

    // MARK: 6. Sculpted S-Curved Chrome Tonearm + Counterweight + 3-Hole Headshell + Warm Amber Needle Glow!
    ctx.saveGState()
    ctx.translateBy(x: pivotX, y: pivotY)
    // Angle arm gracefully onto the lower-right vinyl grooves (Y-up: positive angle = CCW; negative = CW! Wait: inward-left from bottom is CW = negative!)
    ctx.rotate(by: -17.5 * .pi / 180.0)

    // Cast drop shadow under the entire tonearm assembly
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 8 * s, height: -20 * s), blur: 20 * s, color: NSColor(white: 0, alpha: 0.52).cgColor)

    // Build S-curved wand path (in Y-up local coords: +Y is UP toward counterweight, -Y is DOWN toward vinyl!)
    let tipX: CGFloat = -96 * s
    let tipY: CGFloat = -486 * s
    let wandPath = CGMutablePath()
    wandPath.move(to: CGPoint(x: 24 * s, y: 92 * s))
    wandPath.addLine(to: CGPoint(x: 0, y: 0))
    wandPath.addCurve(
        to: CGPoint(x: tipX, y: tipY),
        control1: CGPoint(x: -40 * s, y: -195 * s),
        control2: CGPoint(x: 34 * s, y: -368 * s)
    )

    // Main metallic chrome S-tube
    ctx.addPath(wandPath)
    ctx.setLineWidth(22 * s)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.setStrokeColor(NSColor(white: 0.84, alpha: 1).cgColor)
    ctx.strokePath()

    // Darker underside shading edge of tube
    ctx.saveGState()
    ctx.translateBy(x: 3.5 * s, y: -2.0 * s)
    ctx.addPath(wandPath)
    ctx.setLineWidth(6 * s)
    ctx.setStrokeColor(NSColor(white: 0.36, alpha: 0.62).cgColor)
    ctx.strokePath()
    ctx.restoreGState()

    // Crisp gleaming white chrome specular reflection along S-curve
    ctx.saveGState()
    ctx.translateBy(x: -3.5 * s, y: 2.0 * s)
    ctx.addPath(wandPath)
    ctx.setLineWidth(6.5 * s)
    ctx.setStrokeColor(NSColor(white: 1.0, alpha: 0.90).cgColor)
    ctx.strokePath()
    ctx.restoreGState()

    // Rear Cylindrical Calibrated Counterweight (upper-right stub)
    ctx.saveGState()
    ctx.translateBy(x: 28 * s, y: 112 * s)
    ctx.rotate(by: -13 * .pi / 180.0)
    let cwRect = CGRect(x: -28 * s, y: -42 * s, width: 56 * s, height: 84 * s)
    let cwPath = CGPath(roundedRect: cwRect, cornerWidth: 11 * s, cornerHeight: 11 * s, transform: nil)
    ctx.saveGState()
    ctx.addPath(cwPath)
    ctx.clip()
    let metalGradColors = [
        NSColor(white: 0.94, alpha: 1).cgColor,
        NSColor(white: 0.46, alpha: 1).cgColor,
        NSColor(white: 0.82, alpha: 1).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: metalGradColors, locations: [0, 0.52, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: -28 * s, y: 0), end: CGPoint(x: 28 * s, y: 0), options: [])
    }
    ctx.setFillColor(NSColor(white: 0.12, alpha: 0.75).cgColor)
    ctx.fill(CGRect(x: -28 * s, y: -20 * s, width: 56 * s, height: 13 * s))
    ctx.restoreGState()
    ctx.addPath(cwPath)
    ctx.setStrokeColor(NSColor(white: 1, alpha: 0.55).cgColor)
    ctx.setLineWidth(2.2 * s)
    ctx.strokePath()
    ctx.restoreGState()

    // Gimbal Yoke Bridge right over pivot (0, 0)
    ctx.saveGState()
    ctx.rotate(by: -13 * .pi / 180.0)
    let yokeRect = CGRect(x: -50 * s, y: -18 * s, width: 100 * s, height: 36 * s)
    let yokePath = CGPath(roundedRect: yokeRect, cornerWidth: 9 * s, cornerHeight: 9 * s, transform: nil)
    ctx.saveGState()
    ctx.addPath(yokePath)
    ctx.clip()
    if let grad = CGGradient(colorsSpace: cs, colors: metalGradColors, locations: [0, 0.5, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 18 * s), end: CGPoint(x: 0, y: -18 * s), options: [])
    }
    ctx.restoreGState()
    ctx.addPath(yokePath)
    ctx.setStrokeColor(NSColor(white: 1, alpha: 0.65).cgColor)
    ctx.setLineWidth(2.2 * s)
    ctx.strokePath()
    ctx.restoreGState()

    // Pivot center cap
    let capR: CGFloat = 18 * s
    ctx.setFillColor(NSColor(white: 0.92, alpha: 1).cgColor)
    ctx.fillEllipse(in: CGRect(x: -capR, y: -capR, width: capR * 2, height: capR * 2))
    ctx.setStrokeColor(NSColor(white: 0.35, alpha: 0.8).cgColor)
    ctx.setLineWidth(2.2 * s)
    ctx.strokeEllipse(in: CGRect(x: -capR, y: -capR, width: capR * 2, height: capR * 2))

    ctx.restoreGState() // end shadow group before glow so glow is crisp!

    // Warm Golden-Amber Pinpoint Stylus Glow right where needle touches vinyl!
    let glowX = tipX - 42 * s
    let glowY = tipY - 52 * s
    let glowR: CGFloat = 68 * s
    ctx.saveGState()
    ctx.setBlendMode(.screen)
    let glowColors = [
        NSColor(calibratedRed: 1.0, green: 0.93, blue: 0.70, alpha: 0.98).cgColor,
        NSColor(calibratedRed: 1.0, green: 0.66, blue: 0.22, alpha: 0.62).cgColor,
        NSColor(calibratedRed: 1.0, green: 0.50, blue: 0.10, alpha: 0.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0, 0.38, 1]) {
        ctx.drawRadialGradient(grad, startCenter: CGPoint(x: glowX, y: glowY), startRadius: 2 * s, endCenter: CGPoint(x: glowX, y: glowY), endRadius: glowR, options: [])
    }
    ctx.restoreGState()

    // Iconic 3-Hole Skeletonized Brushed-Titanium Headshell + Chrome Finger Lift
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 5 * s, height: -12 * s), blur: 14 * s, color: NSColor(white: 0, alpha: 0.50).cgColor)
    ctx.translateBy(x: tipX - 16 * s, y: tipY - 26 * s)
    ctx.rotate(by: -44 * .pi / 180.0)

    // Coupling collar nut
    let nutRect = CGRect(x: -16 * s, y: 42 * s, width: 32 * s, height: 17 * s)
    ctx.setFillColor(NSColor(white: 0.22, alpha: 1).cgColor)
    ctx.addPath(CGPath(roundedRect: nutRect, cornerWidth: 4 * s, cornerHeight: 4 * s, transform: nil))
    ctx.fillPath()

    // Curved chrome finger-lift handle
    ctx.saveGState()
    ctx.translateBy(x: 38 * s, y: -12 * s)
    ctx.rotate(by: -12 * .pi / 180.0)
    let liftRect = CGRect(x: -22 * s, y: -4.5 * s, width: 44 * s, height: 9 * s)
    ctx.setFillColor(NSColor(white: 0.94, alpha: 1).cgColor)
    ctx.addPath(CGPath(roundedRect: liftRect, cornerWidth: 4.5 * s, cornerHeight: 4.5 * s, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // Brushed titanium headshell plate
    let hsRect = CGRect(x: -28 * s, y: -50 * s, width: 56 * s, height: 98 * s)
    let hsPath = CGPath(roundedRect: hsRect, cornerWidth: 11 * s, cornerHeight: 11 * s, transform: nil)
    ctx.saveGState()
    ctx.addPath(hsPath)
    ctx.clip()
    if let grad = CGGradient(colorsSpace: cs, colors: metalGradColors, locations: [0, 0.50, 1]) {
        ctx.drawLinearGradient(grad, start: CGPoint(x: -28 * s, y: 0), end: CGPoint(x: 28 * s, y: 0), options: [])
    }
    ctx.restoreGState()
    ctx.addPath(hsPath)
    ctx.setStrokeColor(NSColor(white: 1, alpha: 0.72).cgColor)
    ctx.setLineWidth(2.4 * s)
    ctx.strokePath()

    // 3 iconic skeletonized audiophile cutouts
    ctx.setFillColor(NSColor(white: 0.13, alpha: 1).cgColor)
    let cut1 = CGRect(x: -13 * s, y: 18 * s, width: 26 * s, height: 12 * s)
    let cut2 = CGRect(x: -13 * s, y: -2 * s, width: 26 * s, height: 12 * s)
    ctx.addPath(CGPath(roundedRect: cut1, cornerWidth: 6 * s, cornerHeight: 6 * s, transform: nil))
    ctx.addPath(CGPath(roundedRect: cut2, cornerWidth: 6 * s, cornerHeight: 6 * s, transform: nil))
    ctx.fillPath()
    ctx.fillEllipse(in: CGRect(x: -7.5 * s, y: -24 * s, width: 15 * s, height: 15 * s))

    // Warm golden diamond stylus tip peeking out bottom
    ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.52, alpha: 1).cgColor)
    ctx.fillEllipse(in: CGRect(x: -6 * s, y: -46 * s, width: 12 * s, height: 12 * s))

    ctx.restoreGState() // headshell
    ctx.restoreGState() // tonearm

    return image
}

func savePNG(_ image: NSImage, to url: URL, pixelSize: Int) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 2)
    }
    try data.write(to: url)
}

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

let master = drawFloatingTurntableIcon(size: 1024)
let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    try savePNG(master, to: outputDir.appendingPathComponent(name), pixelSize: px)
}

print("Generated free-form floating turntable iconset at \(outputDir.path)")
