import AppKit
import SwiftUI

/// One image: a screen, in which appearance, and which languages.
struct Shot {
    let name: String
    var dark = false
    var langs: [Lang] = Lang.allCases
    let make: (Copy, Bool) -> AnyView
}

@MainActor
enum Shots {
    static let all: [Shot] = [
        // A — show and guide
        Shot(name: "a1-panel") { t, dark in AnyView(OptionA.panel(t, dark: dark)) },
        Shot(name: "a2-panel-never") { t, dark in AnyView(OptionA.panelNever(t, dark: dark)) },
        Shot(name: "a3-settings") { t, dark in AnyView(OptionA.settings(t, dark: dark)) },
        Shot(name: "a4-reminder") { t, dark in AnyView(OptionA.reminder(t, dark: dark)) },
        // B — session switch
        Shot(name: "b1-panel") { t, dark in AnyView(OptionB.panel(t, dark: dark)) },
        Shot(name: "b2-confirm") { t, dark in AnyView(OptionB.confirm(t, dark: dark)) },
        Shot(name: "b3-password") { t, dark in AnyView(OptionB.password(t, dark: dark)) },
        Shot(name: "b4-restore") { t, dark in AnyView(OptionB.restore(t, dark: dark)) },
        Shot(name: "b5-panel-pending") { t, dark in AnyView(OptionB.panelPending(t, dark: dark)) },
        Shot(name: "b6-settings") { t, dark in AnyView(OptionB.settings(t, dark: dark)) },
        // C — no re-lock after Screen Sharing
        Shot(name: "c1-panel") { t, dark in AnyView(OptionC.panel(t, dark: dark)) },
        Shot(name: "c2-confirm") { t, dark in AnyView(OptionC.confirm(t, dark: dark)) },
        Shot(name: "c3-panel-approval") { t, dark in AnyView(OptionC.panelApproval(t, dark: dark)) },
        Shot(name: "c4-settings") { t, dark in AnyView(OptionC.settings(t, dark: dark)) },
        // Dark samples (English)
        Shot(name: "a2-panel-never-dark", dark: true, langs: [.en]) { t, dark in AnyView(OptionA.panelNever(t, dark: dark)) },
        Shot(name: "b1-panel-dark", dark: true, langs: [.en]) { t, dark in AnyView(OptionB.panel(t, dark: dark)) },
        Shot(name: "c1-panel-dark", dark: true, langs: [.en]) { t, dark in AnyView(OptionC.panel(t, dark: dark)) },
        Shot(name: "c4-settings-dark", dark: true, langs: [.en]) { t, dark in AnyView(OptionC.settings(t, dark: dark)) },
    ]
}

@main
enum RenderMockups {
    /// Usage: render-mockups <repo root> <images dir> <copy table path> [name filter]
    @MainActor static func main() {
        let args = CommandLine.arguments
        guard args.count >= 4 else {
            FileHandle.standardError.write(Data("usage: render-mockups <repo> <images-dir> <copy.md> [filter]\n".utf8))
            exit(2)
        }
        Assets.repo = args[1]
        let images = URL(fileURLWithPath: args[2], isDirectory: true)
        let filter = args.count > 4 ? args[4] : nil

        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)  // never shows a window or takes focus

        for shot in Shots.all where filter.map({ shot.name.contains($0) }) ?? true {
            for lang in shot.langs {
                let url = images.appendingPathComponent("\(shot.name)-\(lang.rawValue).jpg")
                let view = shot.make(Copy(lang: lang), shot.dark)
                do {
                    let size = try render(view, dark: shot.dark, to: url)
                    print("\(url.lastPathComponent)  \(Int(size.width))×\(Int(size.height)) pt")
                } catch {
                    FileHandle.standardError.write(Data("failed: \(url.lastPathComponent): \(error)\n".utf8))
                    exit(1)
                }
            }
        }
        if filter == nil {
            try? CopyLog.markdown().write(toFile: args[3], atomically: true, encoding: .utf8)
        }
    }

    struct RenderError: Error {}

    /// Renders at 2x into a JPEG tagged 144 dpi, so it shows at point size. JPEG
    /// keeps the gradient desktop small (PNG was ~800 KB a shot) and opens anywhere,
    /// including the GitHub mobile app.
    @MainActor static func render(_ view: AnyView, dark: Bool, to url: URL) throws -> CGSize {
        guard let appearance = NSAppearance(named: dark ? .darkAqua : .aqua) else { throw RenderError() }
        var image: CGImage?
        appearance.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: view.environment(\.colorScheme, dark ? .dark : .light))
            renderer.scale = 2
            image = renderer.cgImage
        }
        guard let image else { throw RenderError() }
        let rep = NSBitmapImageRep(cgImage: image)
        let size = CGSize(width: image.width / 2, height: image.height / 2)
        rep.size = size
        guard let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82]) else {
            throw RenderError()
        }
        try data.write(to: url)
        return size
    }
}
