import SwiftUI

// The menu-bar panel, rebuilt from OpenCaffeine/MenuBar/MenuPanelView.swift with
// static state so it can be rendered offline. The building blocks below are
// copies of that file's private views (same metrics); MacSwitch, the fonts, and
// the coffee glyph come from the app's own sources (see render.sh). Prototype
// only: the real change would add rows to MenuPanelView itself.

struct PanelModel {
    var active = true
    var countdown = "1:42:07"
    var forever = false
    var progress = 0.85
    var selectedChip = 7  // 2h
    var keepDisplayAwake = true
}

struct ProtoPanel: View {
    let t: Copy
    var model = PanelModel()
    /// Shown under the header (option C's mode banner).
    var banner: AnyView?
    /// Rows after "Keep display awake" (options A and B).
    var rows: AnyView?

    var body: some View {
        VStack(spacing: 0) {
            header
            if let banner { banner }
            hero
            durations
            actions
            keepDisplayAwakeRow
            if let rows { rows }
            footer
        }
        .padding(16)
        .frame(width: 320)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: Assets.glyph).resizable().frame(width: 26, height: 26)
            Text(verbatim: "Open Caffeine").font(.system(size: 15, weight: .semibold))
            Spacer()
            StatusPill(t: t, active: model.active)
        }
        .padding(.bottom, 14)
    }

    private var hero: some View {
        VStack(spacing: 4) {
            ZStack {
                ProgressRing(progress: model.active ? model.progress : 0, size: 120, lineWidth: 6)
                CupBadge(active: model.active)
            }
            Text(model.active ? model.countdown : t("Asleep", "꺼짐"))
                .font(.macCountdown(26))
                .padding(.top, 6)
            Text(subtitle)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 14)
    }

    private var subtitle: String {
        guard model.active else { return t("Click the cup to stay awake", "컵을 클릭하면 깨어 있습니다") }
        return model.forever
            ? t("Awake — no time limit", "깨어 있음 — 시간 제한 없음")
            : t("remaining · Mac stays awake", "남음 · Mac이 깨어 있습니다")
    }

    private var chipLabels: [String] {
        t.lang == .en
            ? ["∞", "5m", "10m", "15m", "30m", "45m", "1h", "2h", "4h", "6h", "12h", "···"]
            : ["∞", "5분", "10분", "15분", "30분", "45분", "1시간", "2시간", "4시간", "6시간", "12시간", "···"]
    }

    private var durations: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t("KEEP AWAKE FOR", "깨어 있는 시간"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(Array(chipLabels.enumerated()), id: \.offset) { index, label in
                    Chip(label: label, selected: index == model.selectedChip)
                }
            }
        }
        .padding(.top, 4)
    }

    private var actions: some View {
        HStack(spacing: 6) {
            ActionTile(icon: "moon", title: t("Screensaver", "화면 보호기"))
            ActionTile(icon: "display", title: t("Display Off", "디스플레이 끄기"))
        }
        .padding(.top, 12)
    }

    private var keepDisplayAwakeRow: some View {
        PanelSwitchRow(title: t("Keep display awake", "디스플레이 켜 두기"), isOn: model.keepDisplayAwake)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 4) {
                FootButton(icon: "gearshape", title: t("Preferences", "설정"))
                FootButton(icon: "info.circle", title: t("About", "정보"))
                Spacer()
                FootButton(icon: "power", title: t("Quit", "종료"))
            }
            .padding(.top, 10)
        }
        .padding(.top, 12)
    }
}

// MARK: - New rows for the screen-lock option

/// Same shape as the lid row: secondary title, switch, optional caption below.
struct PanelSwitchRow: View {
    let title: String
    let isOn: Bool
    var caption: AnyView?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.system(size: 12.5)).foregroundStyle(.secondary)
                Spacer()
                MacSwitch(title, isOn: .constant(isOn))
            }
            if let caption { caption }
        }
        .padding(.top, 8)
    }
}

/// A read-only status row: secondary title, trailing value that opens details.
struct PanelStatusRow: View {
    let title: String
    let value: String
    let icon: String
    var tint: Color = .primary
    var caption: AnyView?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 12.5)).foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: icon).font(.system(size: 10.5, weight: .semibold))
                    Text(value).font(.system(size: 12.5, weight: .medium))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .foregroundStyle(tint)
            }
            .frame(minHeight: 22)
            if let caption { caption }
        }
        .padding(.top, 8)
    }
}

/// The 11 pt line under a panel row. An optional leading symbol and a trailing
/// accent-colored link, like the lid row's approval hint.
struct PanelCaption: View {
    let text: String
    var tint: Color = .secondary
    var icon: String?
    var iconTint: Color?
    var link: String?

    var body: some View {
        var line = Text("")
        if let icon {
            line = line + Text(Image(systemName: icon)).foregroundStyle(iconTint ?? tint) + Text(" ")
        }
        line = line + Text(text).foregroundStyle(tint)
        if let link {
            line = line + Text(" ") + Text(link).foregroundStyle(Color.accentColor)
        }
        return line
            .font(.system(size: 11))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "Lock: Immediately → Off for this session".
struct LockTransitionCaption: View {
    let t: Copy
    let from: String
    let to: String

    var body: some View {
        let line = Text(Image(systemName: "lock.open.fill")).foregroundStyle(Color.orange)
            + Text(" ") + Text(t("Lock:", "잠금:")).foregroundStyle(.secondary)
            + Text(" \(from) → ").foregroundStyle(.secondary)
            + Text(to).fontWeight(.semibold).foregroundStyle(.primary)
        return line.font(.system(size: 11)).frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Copies of MenuPanelView's private components

struct StatusPill: View {
    let t: Copy
    let active: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(active ? Color.green : Color.secondary)
                .frame(width: 7, height: 7)
                .shadow(color: active ? .green.opacity(0.8) : .clear, radius: 2.5)
            Text(active ? t("Awake", "깨어 있음") : t("Idle", "대기")).font(.system(size: 11.5, weight: .medium))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 9).frame(height: 22)
        .background(.quaternary, in: Capsule())
    }
}

struct ProgressRing: View {
    var progress: Double
    var size: CGFloat
    var lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }
}

struct CupShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 20
        func pt(_ unitX: CGFloat, _ unitY: CGFloat) -> CGPoint { CGPoint(x: unitX * scale, y: unitY * scale) }
        var path = Path()
        path.move(to: pt(4, 8))
        path.addLine(to: pt(15, 8))
        path.addLine(to: pt(15, 12.5))
        path.addQuadCurve(to: pt(10.5, 17), control: pt(15, 17))
        path.addLine(to: pt(8.5, 17))
        path.addQuadCurve(to: pt(4, 12.5), control: pt(4, 17))
        path.addLine(to: pt(4, 8))
        path.closeSubpath()
        path.move(to: pt(15, 9.5))
        path.addLine(to: pt(17, 9.5))
        path.addQuadCurve(to: pt(17, 13.9), control: pt(19.2, 11.7))
        path.addLine(to: pt(15, 13.9))
        path.move(to: pt(7, 2.5))
        path.addCurve(to: pt(7, 5), control1: pt(6.3, 3.3), control2: pt(6.3, 4.2))
        path.move(to: pt(10.5, 2.5))
        path.addCurve(to: pt(10.5, 5), control1: pt(9.8, 3.3), control2: pt(9.8, 4.2))
        return path
    }
}

struct CupBadge: View {
    let active: Bool

    var body: some View {
        CupShape()
            .stroke(
                active ? Color.accentColor : Color.secondary,
                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            )
            .frame(width: 46, height: 46)
            .frame(width: 90, height: 90)
            .background(Circle().fill(active ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.06)))
    }
}

struct Chip: View {
    let label: String
    let selected: Bool

    var body: some View {
        Text(label)
            .font(.system(size: 12.5, weight: .medium))
            .frame(maxWidth: .infinity).frame(height: Tokens.Space.chip)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background {
                RoundedRectangle(cornerRadius: 8).fill(selected ? Color.accentColor : Color.primary.opacity(0.06))
            }
            .overlay {
                if !selected { RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.08)) }
            }
    }
}

struct ActionTile: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(.secondary)
            Text(title).font(.macControl).foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity).frame(height: 42)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.05)))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6), lineWidth: 0.5)
        )
    }
}

struct FootButton: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 12))
            Text(title).font(.system(size: 12, weight: .medium))
        }
        .padding(.horizontal, 8).frame(height: 26)
        .foregroundStyle(Color.secondary)
    }
}
