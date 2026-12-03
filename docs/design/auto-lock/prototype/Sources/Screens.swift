import SwiftUI

// The three proposals. Each screen is a plain view built from PanelKit and
// Chrome; Main.swift renders them in English and Korean, light and dark.

// MARK: - Shared: what can lock this Mac

enum TriggerState {
    /// Lock setting untouched ("Immediately"): only idle locks are avoided (A).
    case lockOn
    /// Lock setting off while the option applies (B).
    case lockOff
    /// Only Screen Sharing's re-lock is skipped (C).
    case sharingOnly
}

struct LockTriggersGroup: View {
    let t: Copy
    let state: TriggerState

    var body: some View {
        SettingsGroup {
            IconRow(
                icon: "moon.zzz",
                title: t("Screen saver or display sleep when idle", "유휴 상태의 화면 보호기·디스플레이 잠자기"),
                subtitle: t("Kept away while “Keep the screen on” is on.", "‘화면 켜 두기’가 켜져 있으면 막습니다."),
                first: true
            ) { StatusTag(kind: .blocked, text: t("Blocked", "막음")) }
            IconRow(
                icon: "rectangle.on.rectangle",
                title: t("Screen Sharing disconnects", "화면 공유 연결 끊김"),
                subtitle: t("If the Mac was locked when you connected.", "연결할 때 잠겨 있었던 경우.")
            ) { state == .lockOn ? locks : wontLock }
            IconRow(icon: "display", title: t("Display Off, hot corner, closing the lid", "디스플레이 끄기, 핫 코너, 덮개 닫기")) {
                state == .lockOff ? wontLock : locks
            }
            IconRow(icon: "powersleep", title: t("Waking from sleep", "잠자기에서 깨어날 때")) {
                state == .lockOff ? wontLock : locks
            }
            IconRow(
                icon: "lock",
                title: t("Lock Screen (⌃⌘Q)", "화면 잠금(⌃⌘Q)"),
                subtitle: t("Your call — never blocked.", "직접 잠그는 것은 막지 않습니다.")
            ) { StatusTag(kind: .always, text: t("Always locks", "항상 잠김")) }
        }
    }

    private var locks: StatusTag { StatusTag(kind: .locks, text: t("Locks", "잠김")) }
    private var wontLock: StatusTag { StatusTag(kind: .blocked, text: t("Won't lock", "안 잠김")) }
}

// MARK: - Option A: show and guide (the app changes nothing)

enum OptionA {
    static func panel(_ t: Copy, dark: Bool) -> some View {
        let caption = PanelCaption(
            text: t(
                "Your Mac still locks if Screen Sharing disconnects or the display turns off.",
                "화면 공유 연결이 끊기거나 디스플레이가 꺼지면 여전히 잠깁니다."
            ),
            link: t("Change…", "변경…")
        )
        let row = PanelStatusRow(
            title: t("Screen lock", "화면 잠금"),
            value: t("Immediately", "즉시"),
            icon: "lock.fill",
            caption: AnyView(caption)
        )
        return PanelScene(t: t, dark: dark, panel: ProtoPanel(t: t, rows: AnyView(row)), countdown: "1:42:07")
    }

    /// The user already set "Never" in System Settings: say so, plainly.
    static func panelNever(_ t: Copy, dark: Bool) -> some View {
        let caption = PanelCaption(
            text: t(
                "Anyone at this Mac can use it without a password. You'll get a reminder when the session ends.",
                "이 Mac 앞에 있는 누구나 암호 없이 쓸 수 있습니다. 세션이 끝나면 알려 드립니다."
            ),
            tint: .orange
        )
        let row = PanelStatusRow(
            title: t("Screen lock", "화면 잠금"),
            value: t("Never", "안 함"),
            icon: "lock.open.fill",
            tint: .orange,
            caption: AnyView(caption)
        )
        return PanelScene(
            t: t, dark: dark, panel: ProtoPanel(t: t, rows: AnyView(row)), countdown: "1:42:07", lockBadge: true
        )
    }

    static func settings(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            SettingsWindow(t: t, dark: dark) {
                SettingsGroupLabel(text: t("Lock Screen setting", "잠금 화면 설정"))
                SettingsGroup {
                    SettingsRow(
                        t("Require password", "암호 요구"),
                        subtitle: t(
                            "After the screen saver starts or the display turns off.",
                            "화면 보호기가 시작되거나 디스플레이가 꺼진 뒤."
                        ),
                        first: true
                    ) {
                        Text(t("Immediately", "즉시")).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    SettingsRow(
                        t("Change it in System Settings", "시스템 설정에서 변경"),
                        subtitle: t("Open Caffeine only reads this setting.", "Open Caffeine은 이 설정을 읽기만 합니다.")
                    ) {
                        PillButton(title: t("Open Lock Screen Settings…", "잠금 화면 설정 열기…"))
                    }
                }
                SettingsGroupLabel(text: t("What can lock this Mac during a session", "세션 중 잠기는 경우"))
                LockTriggersGroup(t: t, state: .lockOn)
                SettingsGroupLabel(text: t("Reminder", "알림"))
                SettingsGroup {
                    SettingsRow(
                        t("Remind me to turn screen lock back on", "화면 잠금을 다시 켜라고 알림"),
                        subtitle: t(
                            "If it's set to Never when a session ends, you get a notification.",
                            "세션이 끝날 때 ‘안 함’으로 되어 있으면 알림을 보냅니다."
                        ),
                        first: true,
                        isOn: .constant(true)
                    )
                }
            }
        }
    }

    static func reminder(_ t: Copy, dark: Bool) -> some View {
        NotificationScene(t: t, dark: dark) { origin in
            NotificationCard(
                t: t,
                dark: dark,
                origin: origin,
                title: t("Screen lock is still off", "화면 잠금이 아직 꺼져 있습니다"),
                message: t(
                    "Your session ended. Turn “Require password” back on in System Settings.",
                    "세션이 끝났습니다. 시스템 설정에서 ‘암호 요구’를 다시 켜세요."
                ),
                actions: [t("Open Settings", "설정 열기"), t("Later", "나중에")]
            )
        }
    }
}

// MARK: - Option B: session switch (the app changes it with your password)

enum OptionB {
    static func panel(_ t: Copy, dark: Bool) -> some View {
        let caption = LockTransitionCaption(t: t, from: t("Immediately", "즉시"), to: t("Off for this session", "이 세션 동안 꺼짐"))
        let row = PanelSwitchRow(title: t("Don't lock the screen", "화면 잠그지 않기"), isOn: true, caption: AnyView(caption))
        return PanelScene(
            t: t, dark: dark, panel: ProtoPanel(t: t, rows: AnyView(row)), countdown: "1:42:07", lockBadge: true
        )
    }

    /// The session ended while nobody was there to type the password.
    static func panelPending(_ t: Copy, dark: Bool) -> some View {
        let caption = PanelCaption(
            text: t("Screen lock is still off.", "화면 잠금이 아직 꺼져 있습니다."),
            tint: .orange,
            icon: "exclamationmark.triangle.fill",
            link: t("Turn It Back On…", "다시 켜기…")
        )
        let row = PanelSwitchRow(title: t("Don't lock the screen", "화면 잠그지 않기"), isOn: true, caption: AnyView(caption))
        var model = PanelModel()
        model.active = false
        return PanelScene(t: t, dark: dark, panel: ProtoPanel(t: t, model: model, rows: AnyView(row)), lockBadge: true)
    }

    static func confirm(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            AlertCard(
                dark: dark,
                icon: .caution,
                title: t("Turn off screen lock during sessions?", "세션 동안 화면 잠금을 끌까요?"),
                message: t(
                    """
                    While a session runs, your Mac won't ask for a password after the screen saver, Display Off, \
                    sleep, or a Screen Sharing disconnect. Anyone who can reach it can use it.

                    macOS asks for your login password to change this: once to turn it off, and again to turn it \
                    back on. Open Caffeine doesn't save it.
                    """,
                    """
                    세션이 실행되는 동안에는 화면 보호기, 디스플레이 끄기, 잠자기, 화면 공유 연결 끊김 뒤에도 \
                    암호를 묻지 않습니다. 이 Mac에 손이 닿는 사람은 누구나 쓸 수 있습니다.

                    이 설정을 바꾸려면 macOS가 로그인 암호를 요구합니다. 끌 때 한 번, 다시 켤 때 한 번입니다. \
                    Open Caffeine은 암호를 저장하지 않습니다.
                    """
                ),
                buttons: [AlertButtonSpec(title: t("Continue", "계속"), isDefault: true), AlertButtonSpec(title: t("Cancel", "취소"))]
            )
        }
    }

    static func password(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            AlertCard(
                dark: dark,
                title: t("Enter your password to turn off screen lock", "화면 잠금을 끄려면 암호를 입력하세요"),
                message: t(
                    """
                    Open Caffeine passes it to macOS once and doesn't keep it. Screen lock goes back to \
                    “Immediately” when the session ends.
                    """,
                    "Open Caffeine은 암호를 macOS에 한 번 전달하고 보관하지 않습니다. 세션이 끝나면 화면 잠금은 다시 ‘즉시’로 돌아갑니다."
                ),
                accessory: AnyView(SecureFieldMock(placeholder: t("Login password", "로그인 암호"), dots: 8)),
                buttons: [
                    AlertButtonSpec(title: t("Turn Off Screen Lock", "화면 잠금 끄기"), isDefault: true),
                    AlertButtonSpec(title: t("Cancel", "취소")),
                ],
                stacked: true
            )
        }
    }

    static func restore(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            AlertCard(
                dark: dark,
                title: t("Turn screen lock back on?", "화면 잠금을 다시 켤까요?"),
                message: t(
                    "The session ended. Enter your password to set “Require password” back to Immediately.",
                    "세션이 끝났습니다. 암호를 입력하면 ‘암호 요구’를 다시 ‘즉시’로 되돌립니다."
                ),
                accessory: AnyView(SecureFieldMock(placeholder: t("Login password", "로그인 암호"))),
                buttons: [
                    AlertButtonSpec(title: t("Turn On", "다시 켜기"), isDefault: true),
                    AlertButtonSpec(title: t("Not Now", "나중에")),
                ]
            )
        }
    }

    static func settings(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            SettingsWindow(t: t, dark: dark) {
                SettingsGroupLabel(text: t("Screen lock", "화면 잠금"))
                SettingsGroup {
                    SettingsRow(
                        t("Don't lock the screen", "화면 잠그지 않기"),
                        subtitle: t(
                            "Turns off “Require password” while Open Caffeine keeps your Mac awake. Asks for your login password each time it changes.",
                            "Open Caffeine이 Mac을 깨워 두는 동안 ‘암호 요구’를 끕니다. 바꿀 때마다 로그인 암호를 묻습니다."
                        ),
                        first: true,
                        isOn: .constant(true)
                    )
                    SettingsRow(t("When", "적용 범위")) {
                        MacSegmentedControl(selection: .constant(0), values: [0, 1, 2]) { value, selected in
                            Text([t("During sessions", "세션 중"), t("On power adapter", "전원 연결 시"), t("Always", "항상")][value])
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(selected ? Color.primary : Color.secondary)
                        }
                    }
                    SettingsRow(t("Right now", "현재")) {
                        HStack(spacing: 4) {
                            Image(systemName: "lock.open.fill").foregroundStyle(.orange)
                            Text(t("Off for this session", "이 세션 동안 꺼짐"))
                        }
                        .font(.system(size: 13))
                    }
                    SettingsRow(
                        t("Goes back to", "되돌릴 값"),
                        subtitle: t("Saved when screen lock was turned off.", "화면 잠금을 끌 때 저장해 둔 값입니다.")
                    ) {
                        Text(t("Immediately", "즉시")).font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                }
                GroupFootnote(text: t(
                    """
                    Turning it back on needs your password too. If a session ends while you're away, the menu bar \
                    keeps a badge and Open Caffeine asks again when you're back, or right after it restarts.
                    """,
                    "다시 켤 때도 암호가 필요합니다. 자리를 비운 사이 세션이 끝나면 메뉴 막대에 표시가 남고, 돌아왔을 때나 앱이 다시 시작될 때 다시 묻습니다."
                ))
                SettingsGroupLabel(text: t("What can lock this Mac during a session", "세션 중 잠기는 경우"))
                LockTriggersGroup(t: t, state: .lockOff)
            }
        }
    }
}

// MARK: - Option C: no re-lock after Screen Sharing (the helper flips one setting)

enum OptionC {
    private static func sharingRow(_ t: Copy, caption: AnyView) -> PanelSwitchRow {
        PanelSwitchRow(
            title: t("Stay unlocked after Screen Sharing", "화면 공유 후 잠금 해제 유지"),
            isOn: true,
            caption: caption
        )
    }

    static func panel(_ t: Copy, dark: Bool) -> some View {
        let caption = PanelCaption(
            text: t(
                "Disconnecting won't lock this Mac while it's awake.",
                "깨어 있는 동안에는 연결을 끊어도 잠기지 않습니다."
            ),
            icon: "lock.open.fill",
            iconTint: .orange
        )
        var model = PanelModel()
        model.forever = true
        model.countdown = "∞"
        model.progress = 1
        model.selectedChip = 0
        let rows = AnyView(sharingRow(t, caption: AnyView(caption)))
        return PanelScene(t: t, dark: dark, panel: ProtoPanel(t: t, model: model, rows: rows), countdown: "∞")
    }

    /// First use on a Mac that hasn't allowed the helper yet (same flow as lid mode).
    static func panelApproval(_ t: Copy, dark: Bool) -> some View {
        let caption = PanelCaption(
            text: t(
                "Allow Open Caffeine in System Settings to finish setting this up.",
                "시스템 설정에서 Open Caffeine을 허용하면 설정이 끝납니다."
            ),
            tint: .accentColor
        )
        var model = PanelModel()
        model.forever = true
        model.countdown = "∞"
        model.progress = 1
        model.selectedChip = 0
        let rows = AnyView(sharingRow(t, caption: AnyView(caption)))
        return PanelScene(t: t, dark: dark, panel: ProtoPanel(t: t, model: model, rows: rows), countdown: "∞")
    }

    static func confirm(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            AlertCard(
                dark: dark,
                title: t("Keep this Mac unlocked after Screen Sharing?", "화면 공유 후에도 이 Mac을 잠그지 않을까요?"),
                message: t(
                    """
                    When a Screen Sharing session ends, macOS locks the Mac again if it was locked when the \
                    session began. With this on, it stays unlocked while Open Caffeine keeps it awake, so anyone \
                    at the Mac can use it.

                    Open Caffeine's helper changes this one setting. You allow the helper once in System Settings; \
                    your password isn't needed. The setting goes back when the session ends or Open Caffeine quits.
                    """,
                    """
                    화면 공유 세션이 끝나면 macOS는 세션을 시작할 때 잠겨 있던 Mac을 다시 잠급니다. 이 옵션을 \
                    켜면 Open Caffeine이 Mac을 깨워 두는 동안에는 잠기지 않으므로, Mac 앞에 있는 누구나 쓸 수 \
                    있습니다.

                    Open Caffeine 도우미가 이 설정 하나만 바꿉니다. 도우미는 시스템 설정에서 한 번만 허용하면 \
                    되고, 암호는 필요 없습니다. 세션이 끝나거나 Open Caffeine을 종료하면 원래대로 돌아갑니다.
                    """
                ),
                buttons: [AlertButtonSpec(title: t("Continue", "계속"), isDefault: true), AlertButtonSpec(title: t("Cancel", "취소"))],
                width: 320
            )
        }
    }

    static func settings(_ t: Copy, dark: Bool) -> some View {
        Backdrop(dark: dark) {
            SettingsWindow(t: t, dark: dark) {
                SettingsGroupLabel(text: t("Screen Sharing", "화면 공유"))
                SettingsGroup {
                    SettingsRow(
                        t("Stay unlocked after Screen Sharing", "화면 공유 후 잠금 해제 유지"),
                        subtitle: t(
                            "When you disconnect, macOS locks the Mac again if it was locked when you connected. This skips that while Open Caffeine keeps the Mac awake.",
                            "연결을 끊으면 macOS는 연결할 때 잠겨 있던 Mac을 다시 잠급니다. Open Caffeine이 Mac을 깨워 두는 동안에는 이 과정을 건너뜁니다."
                        ),
                        first: true,
                        isOn: .constant(true)
                    )
                    SettingsRow(t("When", "적용 범위")) {
                        MacSegmentedControl(selection: .constant(0), values: [0, 1]) { value, selected in
                            Text([t("During sessions", "세션 중"), t("Always", "항상")][value])
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(selected ? Color.primary : Color.secondary)
                        }
                    }
                    SettingsRow(
                        t("Helper", "도우미"),
                        subtitle: t("Changes only this setting. No password needed.", "이 설정만 바꿉니다. 암호는 필요 없습니다.")
                    ) { StatusTag(kind: .blocked, text: t("Allowed", "허용됨")) }
                    SettingsRow(
                        t("Goes back to", "되돌릴 값"),
                        subtitle: t(
                            "When the session ends, Open Caffeine quits, or after a crash.",
                            "세션이 끝나거나 앱을 종료하거나 비정상 종료된 뒤."
                        )
                    ) {
                        Text(t("Lock again (macOS default)", "다시 잠금(macOS 기본값)"))
                            .font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                }
                SettingsGroupLabel(text: t("What can lock this Mac during a session", "세션 중 잠기는 경우"))
                LockTriggersGroup(t: t, state: .sharingOnly)
                SettingsGroupLabel(text: t("Lock Screen setting", "잠금 화면 설정"))
                SettingsGroup {
                    SettingsRow(
                        t("Require password", "암호 요구"),
                        subtitle: t(
                            "Display Off, the lid, and sleep still lock the Mac. To stop those too, choose Never in System Settings.",
                            "디스플레이 끄기, 덮개, 잠자기 뒤에는 여전히 잠깁니다. 이것까지 막으려면 시스템 설정에서 ‘안 함’을 고르세요."
                        ),
                        first: true
                    ) {
                        HStack(spacing: 10) {
                            Text(t("Immediately", "즉시")).font(.system(size: 13)).foregroundStyle(.secondary)
                            PillButton(title: t("Open…", "열기…"))
                        }
                    }
                }
            }
        }
    }
}
