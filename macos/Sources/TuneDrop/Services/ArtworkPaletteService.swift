import Foundation
import SwiftUI
import AppKit

/// Extracts harmonious dominant colors from a remote thumbnail URL or local NSImage
/// so the Liquid Glass backdrop adapts dynamically to each track's real album artwork.
actor ArtworkPaletteService {
    static let shared = ArtworkPaletteService()
    private var cache: [String: [Color]] = [:]

    func extractColors(from urlString: String?) async -> [Color] {
        guard let urlString, !urlString.isEmpty else { return [] }
        if let cached = cache[urlString] {
            return cached
        }
        guard let nsImage = await ArtworkImageStore.shared.loadImage(from: urlString) else {
            return []
        }
        let colors = Self.computePalette(from: nsImage)
        cache[urlString] = colors
        return colors
    }

    static func computePalette(from image: NSImage) -> [Color] {
        let sampleW = 24
        let sampleH = 24

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: sampleW,
            pixelsHigh: sampleH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return [] }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .medium
        image.draw(in: NSRect(x: 0, y: 0, width: sampleW, height: sampleH))
        NSGraphicsContext.restoreGraphicsState()

        struct Bucket {
            var rSum: Double = 0
            var gSum: Double = 0
            var bSum: Double = 0
            var weight: Double = 0
        }

        // Quantize hue into 12 buckets (30 deg each) to separate distinct artistic tones
        var buckets = Array(repeating: Bucket(), count: 12)
        var fallbackR = 0.0, fallbackG = 0.0, fallbackB = 0.0, fallbackCount = 0.0

        for y in 0..<sampleH {
            for x in 0..<sampleW {
                guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let r = Double(color.redComponent)
                let g = Double(color.greenComponent)
                let b = Double(color.blueComponent)
                let a = Double(color.alphaComponent)
                guard a > 0.5 else { continue }

                var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, alpha: CGFloat = 0
                color.getHue(&h, saturation: &s, brightness: &v, alpha: &alpha)

                fallbackR += r; fallbackG += g; fallbackB += b; fallbackCount += 1

                // Prefer moderately saturated, mid-to-bright tones (avoid muddy blacks or flat whites)
                guard s > 0.14, v > 0.16, v < 0.96 else { continue }
                let idx = min(11, Int(Double(h) * 12.0))
                let w = Double(s) * (1.0 - abs(Double(v) - 0.62))
                buckets[idx].rSum += r * w
                buckets[idx].gSum += g * w
                buckets[idx].bSum += b * w
                buckets[idx].weight += w
            }
        }

        let sorted = buckets
            .enumerated()
            .filter { $0.element.weight > 0.01 }
            .sorted { $0.element.weight > $1.element.weight }

        var chosen: [(Int, Color)] = []
        for (hueIdx, bucket) in sorted {
            // Keep hue separation so the 3 ambient orbs harmonize with rich depth
            let tooClose = chosen.contains { prev in
                let diff = abs(prev.0 - hueIdx)
                return min(diff, 12 - diff) <= 1
            }
            if tooClose && chosen.count >= 1 { continue }

            let avgR = bucket.rSum / bucket.weight
            let avgG = bucket.gSum / bucket.weight
            let avgB = bucket.bSum / bucket.weight
            let normalized = normalizeForAmbientGlow(r: avgR, g: avgG, b: avgB)
            chosen.append((hueIdx, normalized))
            if chosen.count == 3 { break }
        }

        if chosen.isEmpty, fallbackCount > 0 {
            let avg = normalizeForAmbientGlow(
                r: fallbackR / fallbackCount,
                g: fallbackG / fallbackCount,
                b: fallbackB / fallbackCount
            )
            return [avg]
        }

        return chosen.map { $0.1 }
    }

    private static func normalizeForAmbientGlow(r: Double, g: Double, b: Double) -> Color {
        let ns = NSColor(deviceRed: r, green: g, blue: b, alpha: 1.0)
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
        ns.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
        let clampedS = min(max(Double(s), 0.28), 0.72)
        let clampedV = min(max(Double(v), 0.52), 0.88)
        return Color(hue: Double(h), saturation: clampedS, brightness: clampedV)
    }
}
