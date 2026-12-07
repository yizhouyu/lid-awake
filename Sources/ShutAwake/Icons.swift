import AppKit
import ShutAwakeCore

/// Menu bar looks.
///  ON  — a solid dark-orange pill with a white sun and the text "合盖不睡 开" / "ShutAwake ON".
///        Not a template image, so it stays orange in light and dark menu bars (white on #C2410C ≈ 5:1 contrast).
///  OFF — a plain outline moon-zzz template icon, no text (adapts to light/dark like any system icon).
///  ?   — outline warning triangle + "?" when pmset can't be read.
enum Icons {
    static let onColor = NSColor(srgbRed: 0xC2 / 255.0, green: 0x41 / 255.0, blue: 0x0C / 255.0, alpha: 1)

    static func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight = .regular) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
    }

    static func offImage() -> NSImage {
        let img = symbol("moon.zzz", pointSize: 15) ?? NSImage()
        img.isTemplate = true
        return img
    }

    static func unknownImage() -> NSImage {
        let img = symbol("exclamationmark.triangle", pointSize: 14) ?? NSImage()
        img.isTemplate = true
        return img
    }

    static func onPill(text: String) -> NSImage {
        let font = NSFont.systemFont(ofSize: 12.5, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let sun = symbol("sun.max.fill", pointSize: 12, weight: .bold)
        let sunSize = sun?.size ?? .zero
        let height: CGFloat = 18, padX: CGFloat = 7, gap: CGFloat = 4
        let width = ceil(padX + sunSize.width + gap + textSize.width + padX)
        let img = NSImage(size: NSSize(width: width, height: height), flipped: false) { rect in
            onColor.setFill()
            NSBezierPath(roundedRect: rect, xRadius: height / 2, yRadius: height / 2).fill()
            if let sun {
                // Tint the symbol white.
                let tinted = NSImage(size: sunSize, flipped: false) { r in
                    sun.draw(in: r)
                    NSColor.white.set()
                    r.fill(using: .sourceAtop)
                    return true
                }
                tinted.draw(in: NSRect(x: padX, y: (height - sunSize.height) / 2, width: sunSize.width, height: sunSize.height))
            }
            let ty = (height - textSize.height) / 2
            (text as NSString).draw(at: NSPoint(x: padX + sunSize.width + gap, y: ty), withAttributes: attrs)
            return true
        }
        img.isTemplate = false
        return img
    }

    /// Writes PNG previews of the menu bar item on a light and a dark menu bar strip.
    /// Used for the README screenshots: `ShutAwake --render-preview <dir>`.
    @MainActor
    static func renderPreviews(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, appearanceName, bg) in [("light", NSAppearance.Name.aqua, NSColor(white: 0.93, alpha: 1)),
                                           ("dark", NSAppearance.Name.darkAqua, NSColor(white: 0.13, alpha: 1))] {
            for (stateName, state) in [("off", SleepState.off), ("on", SleepState.on)] {
                let appearance = NSAppearance(named: appearanceName)!
                var png: Data?
                appearance.performAsCurrentDrawingAppearance {
                    png = strip(state: state, background: bg)
                }
                try png?.write(to: dir.appendingPathComponent("menubar-\(stateName)-\(name).png"))
            }
        }
    }

    /// A 2x-scale fake menu bar strip containing the item next to a clock-like label, for previews only.
    private static func strip(state: SleepState, background: NSColor) -> Data? {
        let scale: CGFloat = 2, w: CGFloat = 260, h: CGFloat = 24
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: w, height: h)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        background.setFill()
        NSRect(x: 0, y: 0, width: w, height: h).fill()
        let label = NSColor.labelColor
        let img: NSImage = state == .on ? onPill(text: L.barOn) : offImage()
        var drawn = img
        if img.isTemplate {
            let s = img.size
            drawn = NSImage(size: s, flipped: false) { r in
                img.draw(in: r)
                label.set()
                r.fill(using: .sourceAtop)
                return true
            }
        }
        let x: CGFloat = 16
        drawn.draw(in: NSRect(x: x, y: (h - img.size.height) / 2, width: img.size.width, height: img.size.height))
        let clock = "Sat 11:30" as NSString
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.menuBarFont(ofSize: 0), .foregroundColor: label]
        let cs = clock.size(withAttributes: attrs)
        clock.draw(at: NSPoint(x: w - cs.width - 12, y: (h - cs.height) / 2), withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }

    /// App icon (for Finder / Login Items): orange rounded square with a white sun.
    @MainActor
    static func writeIconset(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for base in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let px = base * scale
                guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
                let s = CGFloat(px)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                let inset = s * 0.1
                let rect = NSRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
                onColor.setFill()
                NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225).fill()
                if let sun = symbol("sun.max.fill", pointSize: s * 0.45, weight: .bold) {
                    let ss = sun.size
                    let tinted = NSImage(size: ss, flipped: false) { r in
                        sun.draw(in: r); NSColor.white.set(); r.fill(using: .sourceAtop); return true
                    }
                    tinted.draw(in: NSRect(x: (s - ss.width) / 2, y: (s - ss.height) / 2, width: ss.width, height: ss.height))
                }
                NSGraphicsContext.restoreGraphicsState()
                let suffix = scale == 2 ? "@2x" : ""
                try rep.representation(using: .png, properties: [:])?
                    .write(to: dir.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
            }
        }
    }
}
