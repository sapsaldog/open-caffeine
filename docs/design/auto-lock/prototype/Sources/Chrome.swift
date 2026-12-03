import AppKit
import SwiftUI

// Everything around the app's own views: a neutral desktop, the menu bar, a
// stand-in for Liquid Glass, alerts, a notification, and the Preferences window
// frame. ImageRenderer draws offscreen, so it can't sample the desktop behind a
// real `.glassEffect` (it comes out blank) or draw AppKit controls (NSAlert,
// NSSwitch, pop-ups render as placeholders). These are drawn in SwiftUI instead.

enum Assets {
    static var repo = "."
    static let glyph = load("OpenCaffeine/Resources/Assets.xcassets/AppGlyph.imageset/tahoe-256.png")
    static let appIcon = load("OpenCaffeine/Resources/Assets.xcassets/AppIcon.appiconset/app-icon-256.png")

    private static func load(_ path: String) -> NSImage {
        NSImage(contentsOfFile: "\(repo)/\(path)") ?? NSImage(size: NSSize(width: 1, height: 1))
    }
}

// MARK: - Desktop

/// A generic abstract wallpaper (no real desktop picture), drawn at a fixed size
/// from the top-left so a blurred copy can line up behind the glass panel.
struct Wallpaper: View {
    let dark: Bool
    static let size = CGSize(width: 480, height: 980)

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: dark
                    ? [Color(red: 0.06, green: 0.10, blue: 0.24), Color(red: 0.16, green: 0.10, blue: 0.30)]
                    : [Color(red: 0.62, green: 0.80, blue: 0.98), Color(red: 0.84, green: 0.76, blue: 0.97)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle()
                .fill(dark ? Color(red: 0.12, green: 0.38, blue: 0.70) : Color(red: 1.0, green: 0.82, blue: 0.66))
                .frame(width: 420, height: 420).blur(radius: 80)
                .position(x: 60, y: 640)
            Circle()
                .fill(dark ? Color(red: 0.50, green: 0.20, blue: 0.60) : Color(red: 0.48, green: 0.72, blue: 0.98))
                .frame(width: 380, height: 380).blur(radius: 90)
                .position(x: 420, y: 220)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
    }
}

/// Liquid Glass stand-in: the wallpaper behind, blurred, under a light or dark
/// tint with a bright rim. The real panel uses `.glassEffect(.regular, …)`.
struct GlassBackground: ViewModifier {
    let dark: Bool
    let origin: CGPoint
    var radius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background(alignment: .topLeading) {
                Wallpaper(dark: dark)
                    .offset(x: -origin.x, y: -origin.y)
                    .blur(radius: 26)
                    .overlay(dark ? Color.black.opacity(0.38) : Color.white.opacity(0.50))
            }
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius).strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(dark ? 0.30 : 0.95), .white.opacity(dark ? 0.06 : 0.40)],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            )
            .shadow(color: .black.opacity(dark ? 0.45 : 0.20), radius: 20, y: 10)
    }
}

extension View {
    func glassStandIn(dark: Bool, origin: CGPoint, radius: CGFloat = 22) -> some View {
        modifier(GlassBackground(dark: dark, origin: origin, radius: radius))
    }
}

/// A crop of the macOS 26 menu bar (transparent, items on the wallpaper) with
/// Open Caffeine's item in its open state and, optionally, a lock-off badge.
struct MenuBarStrip: View {
    let t: Copy
    let dark: Bool
    var countdown: String?
    var lockBadge = false
    var width: CGFloat = 400

    var body: some View {
        let ink: Color = dark ? .white : .black
        return ZStack {
            HStack(spacing: 15) {
                Spacer()
                Image(systemName: "wifi")
                Image(systemName: "switch.2")
                Text(t("9:41 AM", "오전 9:41"))
            }
            .padding(.trailing, 12)
            HStack(spacing: 3) {
                ZStack(alignment: .bottomTrailing) {
                    CoffeeGlyph(type: .coffeeType1, color: ink, zoom: 1.18).frame(width: 18, height: 18)
                    if lockBadge {
                        Image(systemName: "lock.open.fill")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(Color.orange)
                            .padding(1.5)
                            .background(Circle().fill(dark ? Color.black : Color.white))
                            .offset(x: 4, y: 3)
                    }
                }
                if let countdown {
                    Text(countdown).font(.system(size: 13, weight: .medium).monospacedDigit())
                }
            }
            .padding(.horizontal, 8).frame(height: 22)
            .background(Capsule().fill(ink.opacity(0.13)))
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(ink)
        .frame(width: width, height: 30)
    }
}

/// Desktop + menu bar + the panel hanging under its menu-bar item.
struct PanelScene: View {
    let t: Copy
    let dark: Bool
    let panel: ProtoPanel
    var countdown: String?
    var lockBadge = false

    private let origin = CGPoint(x: 40, y: 38)

    var body: some View {
        panel
            .glassStandIn(dark: dark, origin: origin)
            .padding(EdgeInsets(top: origin.y, leading: origin.x, bottom: 46, trailing: origin.x))
            .background(alignment: .topLeading) { Wallpaper(dark: dark) }
            .overlay(alignment: .top) {
                MenuBarStrip(t: t, dark: dark, countdown: countdown, lockBadge: lockBadge)
            }
            .clipped()
    }
}

// MARK: - Alerts (NSAlert look-alike)

struct AlertButtonSpec: Identifiable {
    let title: String
    var isDefault = false
    var id: String { title }
}

enum AlertIconStyle {
    /// App icon: informational / warning alerts.
    case app
    /// Caution triangle with the app icon as a badge: `.critical` alerts.
    case caution
}

/// Tahoe-style alert card: icon, bold title, message, optional accessory, and
/// two side-by-side capsule buttons (default one in the accent color).
struct AlertCard: View {
    let dark: Bool
    var icon: AlertIconStyle = .app
    let title: String
    let message: String
    var accessory: AnyView?
    let buttons: [AlertButtonSpec]
    var width: CGFloat = 300
    /// Long titles stack full width, default on top, as NSAlert does on macOS 26.
    var stacked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            iconView.padding(.bottom, 14)
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
            Text(message)
                .font(.system(size: 11.5))
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            if let accessory { accessory.padding(.top, 12) }
            Group {
                if stacked {
                    VStack(spacing: 8) { ForEach(buttons) { button($0) } }
                } else {
                    HStack(spacing: 8) { ForEach(buttons.reversed()) { button($0) } }
                }
            }
            .padding(.top, 18)
        }
        .padding(20)
        .frame(width: width, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26).fill(dark ? Color(white: 0.17) : Color(white: 0.985)))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color.primary.opacity(dark ? 0.16 : 0.08), lineWidth: 0.5))
        .shadow(color: .black.opacity(dark ? 0.5 : 0.22), radius: 24, y: 12)
    }

    private func button(_ spec: AlertButtonSpec) -> some View {
        Text(spec.title)
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(spec.isDefault ? Color.white : Color.primary)
            .frame(maxWidth: .infinity).frame(height: 28)
            .background(Capsule().fill(spec.isDefault ? Color.accentColor : Color.primary.opacity(0.09)))
    }

    @ViewBuilder private var iconView: some View {
        switch icon {
        case .app:
            Image(nsImage: Assets.appIcon).resizable().frame(width: 60, height: 60)
        case .caution:
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(Color.black.opacity(0.82), Color.yellow)
                    .symbolRenderingMode(.palette)
                    .frame(width: 60, height: 60)
                Image(nsImage: Assets.appIcon).resizable().frame(width: 28, height: 28).offset(x: 6, y: 4)
            }
        }
    }
}

/// A secure text field look-alike for password alerts.
struct SecureFieldMock: View {
    let placeholder: String
    var dots = 0

    var body: some View {
        HStack(spacing: 6) {
            if dots > 0 {
                Text(String(repeating: "●", count: dots)).font(.system(size: 9)).kerning(2)
            } else {
                Text(placeholder).foregroundStyle(.tertiary)
            }
            Rectangle().fill(Color.primary).frame(width: 1, height: 15)
            Spacer()
        }
        .font(.system(size: 13))
        .padding(.horizontal, 9)
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .textBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor.opacity(0.75), lineWidth: 2.5))
    }
}

/// Plain backdrop for windows and alerts (keeps the images small and calm).
struct Backdrop<Content: View>: View {
    let dark: Bool
    let content: Content

    init(dark: Bool, @ViewBuilder content: () -> Content) {
        self.dark = dark
        self.content = content()
    }

    var body: some View {
        content
            .padding(40)
            .background(dark ? Color(white: 0.10) : Color(red: 0.90, green: 0.91, blue: 0.93))
    }
}

// MARK: - Notification

/// macOS 26 alert-style notification: icon, title, body, and a column of actions.
struct NotificationCard: View {
    let t: Copy
    let dark: Bool
    let origin: CGPoint
    let title: String
    let message: String
    let actions: [String]

    var body: some View {
        HStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                Image(nsImage: Assets.appIcon).resizable().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(title).font(.system(size: 13, weight: .semibold))
                        Spacer(minLength: 4)
                        Text(t("now", "지금")).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Text(message).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            Divider()
            VStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
                    if index > 0 { Divider() }
                    Text(action)
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: 92)
        }
        .frame(width: 372)
        .fixedSize(horizontal: false, vertical: true)
        .glassStandIn(dark: dark, origin: origin, radius: 20)
    }
}

struct NotificationScene: View {
    let t: Copy
    let dark: Bool
    let card: (CGPoint) -> NotificationCard
    var lockBadge = true

    private let origin = CGPoint(x: 38, y: 42)

    var body: some View {
        card(origin)
            .padding(EdgeInsets(top: origin.y, leading: origin.x, bottom: 30, trailing: 10))
            .background(alignment: .topLeading) { Wallpaper(dark: dark) }
            .overlay(alignment: .top) {
                MenuBarStrip(t: t, dark: dark, countdown: nil, lockBadge: lockBadge, width: 420)
            }
            .clipped()
    }
}

// MARK: - Preferences window frame (PreferencesScene look-alike)

struct SettingsWindow<Detail: View>: View {
    let t: Copy
    let dark: Bool
    let detail: Detail

    init(t: Copy, dark: Bool, @ViewBuilder detail: () -> Detail) {
        self.t = t
        self.dark = dark
        self.detail = detail()
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(spacing: 0) {
                HStack {
                    Text(t("Screen Lock", "화면 잠금")).font(.system(size: 15, weight: .bold))
                    Spacer()
                }
                .padding(.horizontal, 20)
                .frame(height: 52)
                Divider()
                VStack(spacing: 0) { detail }.padding(20)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: 720)
        .frame(minHeight: 500)
        .fixedSize(horizontal: false, vertical: true)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.black.opacity(dark ? 0.7 : 0.14), lineWidth: 0.5))
        .shadow(color: .black.opacity(dark ? 0.55 : 0.22), radius: 26, y: 14)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
                Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 12, height: 12)
                Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25)).frame(width: 12, height: 12)
            }
            .padding(.leading, 20)
            .frame(height: 52, alignment: .center)
            HStack(spacing: 10) {
                Image(nsImage: Assets.glyph).resizable().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "Open Caffeine").font(.system(size: 13, weight: .semibold))
                    Text(t("Version 1.1.0", "버전 1.1.0")).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
            VStack(spacing: 2) {
                NavRowMock(title: t("General", "일반"), systemImage: "gearshape", tint: .gray)
                NavRowMock(title: t("Duration & Battery", "시간 및 배터리"), systemImage: "clock", tint: .indigo)
                NavRowMock(title: t("Screen Lock", "화면 잠금"), systemImage: "lock.fill", tint: .blue, selected: true)
                NavRowMock(title: t("Updates", "업데이트"), systemImage: "arrow.down.circle", tint: .green)
                NavRowMock(title: t("Feedback", "피드백"), systemImage: "text.bubble", tint: .pink)
            }
            .padding(.horizontal, 10)
            Spacer()
        }
        .frame(width: 216)
        .frame(maxHeight: .infinity)
        .background(dark ? Color(white: 0.19) : Color(white: 0.925))
    }
}

/// Copy of PreferencesScene's private NavRow.
struct NavRowMock: View {
    let title: String
    let systemImage: String
    let tint: Color
    var selected = false

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(tint, in: RoundedRectangle(cornerRadius: 5))
            Text(title).font(.system(size: 13))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background { if selected { RoundedRectangle(cornerRadius: 7).fill(Color.accentColor) } }
        .foregroundStyle(selected ? Color.white : Color.primary)
    }
}

// MARK: - Small settings controls

/// macOS push button look-alike (NSButton can't be drawn offscreen).
struct PillButton: View {
    let title: String
    var prominent = false

    var body: some View {
        Text(title)
            .font(.system(size: 13))
            .lineLimit(1)
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(height: 24)
            .background(Capsule().fill(prominent ? Color.accentColor : Color.primary.opacity(0.08)))
            .overlay(Capsule().strokeBorder(Color.primary.opacity(prominent ? 0 : 0.10), lineWidth: 0.5))
            .fixedSize()
    }
}

/// Trailing status for the "What can lock this Mac" rows.
struct StatusTag: View {
    enum Kind { case blocked, locks, always, pending }

    let kind: Kind
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
            Text(text).font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(tint)
        .fixedSize()
    }

    private var symbol: String {
        switch kind {
        case .blocked: return "checkmark.circle.fill"
        case .locks: return "lock.fill"
        case .always: return "hand.raised.fill"
        case .pending: return "clock.fill"
        }
    }

    private var tint: Color {
        switch kind {
        case .blocked: return .green
        case .locks: return .orange
        case .always: return .secondary
        case .pending: return .secondary
        }
    }
}

/// Leading icon + title/subtitle + trailing view, on top of the app's SettingsRow.
struct IconRow<Trailing: View>: View {
    let icon: String
    let title: String
    var subtitle: String?
    var first = false
    let trailing: Trailing

    init(icon: String, title: String, subtitle: String? = nil, first: Bool = false,
         @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.first = first
        self.trailing = trailing()
    }

    var body: some View {
        VStack(spacing: 0) {
            if !first { Divider().padding(.leading, 44) }
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13))
                    if let subtitle {
                        Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 12)
                trailing
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 40)
        }
    }
}

/// Footnote under a settings group.
struct GroupFootnote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 6)
    }
}
