# 화면 잠금 옵션: 시안

**상태:** 시안. 안을 고른 뒤 구현합니다. 이 폴더에는 실제 기능 코드가 없습니다.
**대상:** Open Caffeine 1.1.0, macOS 26 (Tahoe)

> **English summary.** Open Caffeine keeps a Mac awake, but macOS still locks it. On an always-on Mac
> reached over Screen Sharing, the lock comes from Screen Sharing itself: when a session ends,
> `ScreensharingAgent` locks the Mac again if it was locked when the session began. This folder
> compares three ways to handle that: **A** show the lock state and point to System Settings,
> **B** turn "Require password" off during sessions with `sysadminctl` (password each time), and
> **C** have the existing root helper switch off only Screen Sharing's re-lock (no password,
> automatic restore). Recommended: **C, plus A's status line.** Mockups are rendered from SwiftUI
> that compiles the app's own components (`prototype/`).

## 1. 무엇이 문제인가

항상 켜 두는 Mac을 모니터 없이 화면 공유로 접속해 쓰면서 그 위에서 GUI 자동화를 돌리는 경우입니다.
Open Caffeine 1.1.0은 `PreventUserIdleDisplaySleep`과 `PreventUserIdleSystemSleep`을 잡고 있었지만, 화면 공유
연결을 끊는 순간 Mac이 잠겼고 그 뒤 자동화가 멈췄습니다. 시스템 로그는 이렇습니다.

```
screensharingd: detach IP <private> sessionID …
loginwindow: -[SessionAgentCom SACScreenLockEnabled:] sent by ScreensharingAgent → returning:1
(2초 뒤 CGSSessionScreenLockedTime 기록)
```

Open Caffeine이 잡는 전원 어서션은 **잠자기**만 막습니다. **잠금**은 별개입니다. Mac을 잠그는 경로는 네 가지입니다.

| # | 잠금 경로 | 지금 Open Caffeine이 막나 |
| --- | --- | --- |
| ① | 화면 공유 연결 종료 | 막지 못함 |
| ② | 화면 보호기·디스플레이 꺼짐 뒤 암호 요구 | 유휴 상태로 꺼지는 것만 막음. 디스플레이 끄기 버튼·핫 코너·덮개는 못 막음 |
| ③ | 직접 잠금 (⌃⌘Q, Apple 메뉴) | 막지 않음 (막으면 안 됨) |
| ④ | 잠자기에서 깨어날 때 | 유휴 잠자기만 막음. 덮개·Apple 메뉴 잠자기는 못 막음 |

참고로 Open Caffeine의 **디스플레이 끄기** 버튼도 ‘암호 요구: 즉시’라면 Mac을 잠급니다. 설명에는 "Mac은 계속 동작합니다"라고
되어 있지만, 화면 자동화는 거기서 멈춥니다.

## 2. 조사 결과

표기: **확인(정적)** = macOS 26.5.1 (25F80)의 시스템 바이너리를 읽어서 확인했고 실행은 하지 않음 ·
**확인(문서)** = Apple 문서·스키마 · **보고** = 관리자 커뮤니티 등의 보고 · **미확인** = 기기에서 시험 필요.
이 Mac의 설정은 아무것도 바꾸지 않았습니다. 실행한 명령은 `sysadminctl -screenLock status`, `defaults read`, `ioreg`,
`strings`/`nm`/`otool`뿐입니다.

### 2.1 화면 공유는 "처음 상태로 되돌리기" 때문에 잠근다: 확인(정적)

`ScreensharingAgent`(로그에서 `SACScreenLockEnabled`를 부른 바로 그 프로세스)의 코드 흐름은 다음과 같습니다.

1. 세션 시작 (`ScreenState_Save`): `CGSessionCopyCurrentDictionary()`로 화면이 잠겨 있었는지 기억합니다
   (로그 문구 `"screen is locked"`).
2. 세션 종료 (`ScreenState_Restore`): 아래 세 조건이 모두 참일 때만 `SACLockScreenImmediate()`로 잠급니다.
   - 시작할 때 잠겨 있었다.
   - `com.apple.RemoteManagement`의 `RestoreMachineState` 설정이 `false`가 아니다. `false`이면
     `"pref set to not restore state"`를 남기고 건너뜁니다. 값은
     `CFPreferencesCopyValue("RestoreMachineState", "com.apple.RemoteManagement", kCFPreferencesAnyUser,
     kCFPreferencesCurrentHost)`로 읽습니다(키·도메인 문자열은 lldb로 확인).
   - `SACScreenLockEnabled()`가 참이다. 이 값은 잠금 화면의 ‘암호 요구’ 설정에서 옵니다.

로그에 `SACScreenLockEnabled`가 찍혔다는 것은 **접속할 때 이미 잠겨 있었다**는 뜻입니다. 화면 공유는 그 상태를
되돌렸을 뿐입니다. 그래서 한 번 잠기면 원격으로 풀어도 연결을 끊을 때마다 다시 잠기는 순환이 생깁니다.

막는 방법은 두 가지입니다. `RestoreMachineState`를 `false`로 두거나(C안), ‘암호 요구’를 끄면(B안) 됩니다.
`RestoreMachineState`는 관리자들이 `sudo defaults write /Library/Preferences/com.apple.RemoteManagement
RestoreMachineState -bool NO`로 끄는 것으로 **보고**되어 있습니다. 다만 코드가 읽는 도메인은 *모든 사용자 · 현재
호스트*여서, 이 명령이 쓰는 *모든 호스트* 파일이 반영되는지는 **미확인**입니다(7장 V1). 구현할 때는 읽는 쪽과 같은
API와 도메인(`CFPreferencesSetValue`, 모든 사용자 · 현재 호스트)으로 쓰므로 파일 위치에 기대지 않습니다.

### 2.2 ‘암호 요구’ 설정은 암호 없이는 바꿀 수 없다: 확인(정적)

- `sysadminctl -screenLock status`는 암호 없이 됩니다. 출력은 표준 오류에 `screenLock delay is immediate`,
  `screenLock delay is %d seconds`, `screenLock is off` 중 하나입니다.
- 값을 바꾸면(`immediate|off|<초>`) 입력받은 암호를 **`MKBDeviceSetGracePeriod`(키백 유예 시간)에 그대로 넘기고**,
  이어서 `SACScreenLockPreferencesChanged()`로 loginwindow에 알립니다. 암호가 없으면 오류를 내고 끝납니다.
  잠금 해제가 키백(데이터 보호 키)과 묶여 있어서, **root여도 사용자 암호 없이는 바꿀 수 없습니다**. 그래서 기존 root
  도우미로는 이 설정을 바꿀 수 없습니다.
- loginwindow는 `SACScreenLockEnabled`에 답할 때 키백 유예 시간(`MKBDeviceGetGracePeriod`, `MKBScreenLockEnabled`)을
  봅니다. 관리 설정 `askForPassword=false`가 있으면 유예 시간을 무한대로 둡니다.
- `sysadminctl`은 실행된 **로그인 세션**을 기준으로 동작합니다(보고). 앱 프로세스에서 실행해야 하고, launchd 데몬에서
  실행하면 안 됩니다.
- iPhone 미러링이 자동 인증으로 설정돼 있으면 macOS가 ‘암호 요구’를 **즉시**로 고정합니다(보고).

### 2.3 그 밖의 방법

| 방법 | 결과 |
| --- | --- |
| 구성 프로파일 `com.apple.screensaver` (`askForPassword` 등) | 확인(문서): 수동 설치 허용, 기기 채널. 하지만 macOS 11부터 `profiles` 명령으로 **설치할 수 없고** 시스템 설정에서 사용자가 직접 승인해야 함. 세션마다 켜고 끌 수 없어 제외 |
| `RemovalDate`/`DurationUntilRemoval`로 프로파일 자동 제거 | 스키마상 가능, 실제로 지워지지 않았다는 보고 있음. 제외 |
| `defaults write com.apple.screensaver askForPassword` | 10.13부터 무시됨(보고). 제외 |
| System Events `require password to wake` (AppleScript) | 사전에는 남아 있으나 Sierra 이후 동작 안 함(보고). 제외 |
| `SAC*` 비공개 함수 | 원칙상 쓰지 않음 |
| 암호를 저장해 두고 나중에 복원 | 원칙상 하지 않음 |
| 잠긴 화면 자동 해제 | 원칙상 하지 않음 |

- 잠금 화면 설정 바로가기는 `x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension`입니다
  (확인: 이 Mac의 `LockScreen.appex` 번들 ID).
- 잠금 상태는 `ioreg -n Root -d1`의 `IOConsoleLocked`로 읽을 수 있습니다(확인).
- `PreventUserIdleDisplaySleep`이 화면 보호기 시작까지 막는지는 Apple 문서에 없고 보고도 엇갈립니다(**미확인**).
  문제의 Mac에서는 화면 보호기 대기 20분, 어서션 유지 상태에서 6시간 동안 화면 보호기가 한 번도 돌지 않았습니다.
  다만 자동화 입력이 유휴 시간을 초기화했을 수도 있습니다.

## 3. 세 가지 안 한눈에

| | A. 알려 주기 | B. 세션 동안 잠금 끄기 | **C. 화면 공유 재잠금 막기** |
| --- | --- | --- | --- |
| 막는 경로 | 없음 (상태·안내만) | ① ② ④ | ① |
| 바꾸는 설정 | 없음 | 잠금 화면 ‘암호 요구’ | `RestoreMachineState` 하나 |
| 사용자 암호 | 필요 없음 | 끌 때와 되돌릴 때 매번 | 필요 없음 (도우미를 한 번 허용) |
| 자동 복원 | 해당 없음 (알림) | 사람이 암호를 넣을 때만 | 항상 (세션 종료·앱 종료·크래시·재시동) |
| 권한 도우미 | 안 씀 | 못 씀 (root도 암호 필요) | 기존 도우미에 기능 하나 추가 |
| 비공개 API | 없음 | 없음 | 없음 (문서화 안 된 설정 키 하나) |
| 구현 규모 | 작음 | 중간 | 중간 (덮개 모드 구조 재사용) |
| 가장 큰 약점 | 자동화가 안 됨 | 앱이 암호를 받아 넘김, 무인 복원 불가 | macOS가 키를 바꾸면 효과가 사라짐 |

## 4. 화면 시안

모든 이미지는 `prototype/`의 SwiftUI 코드로 렌더링했습니다. 앱의 `SettingsComponents`(행·스위치·세그먼트),
`Theme`, `CoffeeGlyph`를 그대로 컴파일했고, 패널의 private 컴포넌트는 같은 치수로 옮겨 왔습니다. 화면 밖 렌더링
(`ImageRenderer`)이라 Liquid Glass와 AppKit 컨트롤(NSAlert, 알림)은 같은 모양으로 그린 대체물입니다. 배경 화면과
시각은 가상의 값입니다. 한국어 화면은 String Catalog를 도입한다는 가정 아래 그렸습니다(앱은 현재 영어 전용).
모든 문구의 영·한 대조표는 [`copy.md`](copy.md)에 있습니다.

### A안: 알려 주기 (앱은 아무것도 바꾸지 않음)

패널에 ‘화면 잠금’ 상태 줄을 추가합니다. 세션 중인데 잠길 수 있는 상태이면 이유를 한 줄로 알려 주고,
‘변경…’을 누르면 시스템 설정의 잠금 화면 패널을 엽니다. 사용자가 ‘안 함’으로 바꿔 두었다면 주황색으로 경고하고,
세션이 끝날 때 다시 켜라고 알림을 보냅니다.

| 세션 중 (잠금: 즉시) | 사용자가 ‘안 함’으로 둔 경우 |
| --- | --- |
| <img src="images/a1-panel-en.jpg" width="330"> | <img src="images/a2-panel-never-en.jpg" width="330"> |

<img src="images/a3-settings-en.jpg" width="680">

<img src="images/a4-reminder-en.jpg" width="420">

- **좋은 점:** 위험이 없습니다. 권한도 암호도 필요 없고 모든 빌드에서 동작합니다. "왜 잠겼지?"에 답해 줍니다.
- **아쉬운 점:** 자동화가 안 됩니다. 되돌리기도 사용자 몫입니다.

### B안: 세션 동안 잠금 끄기 (`sysadminctl` + 암호)

패널에 덮개 모드와 같은 모양의 스위치를 둡니다. 세션이 시작되면 암호를 받아 ‘암호 요구’를 끄고, 끝나면 다시 암호를
받아 원래 값으로 되돌립니다.

| 세션 중 | 무인 상태에서 세션이 끝난 뒤 (복원 대기) |
| --- | --- |
| <img src="images/b1-panel-en.jpg" width="330"> | <img src="images/b5-panel-pending-en.jpg" width="330"> |

| 처음 켤 때 경고 | 끌 때 암호 | 세션 종료 시 복원 |
| --- | --- | --- |
| <img src="images/b2-confirm-en.jpg" width="260"> | <img src="images/b3-password-en.jpg" width="260"> | <img src="images/b4-restore-en.jpg" width="260"> |

<img src="images/b6-settings-en.jpg" width="680">

- **좋은 점:** ①②④를 모두 막습니다. 디스플레이 끄기 버튼을 써도 잠기지 않습니다.
- **아쉬운 점:**
  - Open Caffeine이 자체 암호 창으로 로그인 암호를 받아 `sysadminctl`에 넘겨야 합니다. 저장하지는 않지만,
    "서드파티 앱 창에 로그인 암호를 넣는" 습관을 만듭니다.
  - 되돌릴 때도 암호가 필요해서, 자리를 비운 사이 타이머·배터리·크래시로 세션이 끝나면 **복원할 수 없습니다**.
    그동안은 메뉴 막대 배지와 주황색 경고만 남습니다.
  - ‘전원 연결 시’ 범위는 전원이 바뀔 때마다 암호를 물어야 해서 실용성이 떨어집니다.

### C안: 화면 공유 재잠금 막기 (권한 도우미) ← 추천

화면 공유가 "처음 상태로 되돌리며" 잠그는 동작만 끕니다. 덮개 모드에 쓰는 root 도우미가 `RestoreMachineState`
값 하나를 바꾸고, 세션이 끝나면 원래 값으로 되돌립니다. 사용자 암호는 받지 않습니다.

| 세션 중 | 도우미를 아직 허용하지 않은 경우 |
| --- | --- |
| <img src="images/c1-panel-en.jpg" width="330"> | <img src="images/c3-panel-approval-en.jpg" width="330"> |

<img src="images/c2-confirm-en.jpg" width="320">

<img src="images/c4-settings-en.jpg" width="680">

- **좋은 점:**
  - 실제 원인을 가장 좁게 막습니다. 화면 보호기·디스플레이 꺼짐·잠자기 잠금은 그대로 둡니다.
  - 암호가 필요 없어서 무인 상태에서도 항상 원래 값으로 되돌릴 수 있습니다.
  - 기존 도우미의 방식(XPC, 코드 서명 고정, 마커 파일, launchd 재시작 복구)을 그대로 씁니다.
  - 앱 업데이트로 재시작돼도 암호 없이 다시 적용됩니다.
- **아쉬운 점:**
  - Apple이 문서화하지 않은 설정 키에 기대므로 macOS가 바뀌면 효과가 사라질 수 있습니다.
  - ②④는 막지 않습니다. 대신 설정 화면에서 잠금 화면 설정으로 안내합니다.
  - 데스크톱 Mac에서도 도우미를 한 번 허용해야 합니다. 개발자 ID로 서명된 빌드에서만 동작합니다.

<details>
<summary>한국어 화면 보기</summary>

| A 패널 | A 패널 (‘안 함’) | B 패널 | B 패널 (복원 대기) | C 패널 | C 패널 (허용 필요) |
| --- | --- | --- | --- | --- | --- |
| <img src="images/a1-panel-ko.jpg" width="200"> | <img src="images/a2-panel-never-ko.jpg" width="200"> | <img src="images/b1-panel-ko.jpg" width="200"> | <img src="images/b5-panel-pending-ko.jpg" width="200"> | <img src="images/c1-panel-ko.jpg" width="200"> | <img src="images/c3-panel-approval-ko.jpg" width="200"> |

<img src="images/a3-settings-ko.jpg" width="680">
<img src="images/a4-reminder-ko.jpg" width="420">
<img src="images/b2-confirm-ko.jpg" width="260"> <img src="images/b3-password-ko.jpg" width="260"> <img src="images/b4-restore-ko.jpg" width="260">
<img src="images/b6-settings-ko.jpg" width="680">
<img src="images/c2-confirm-ko.jpg" width="320">
<img src="images/c4-settings-ko.jpg" width="680">
</details>

<details>
<summary>다크 모드</summary>

<img src="images/a2-panel-never-dark-en.jpg" width="260"> <img src="images/b1-panel-dark-en.jpg" width="260"> <img src="images/c1-panel-dark-en.jpg" width="260">
<img src="images/c4-settings-dark-en.jpg" width="680">
</details>

## 5. 동작 설계

### 5.1 공통

- **기본값은 꺼짐.** 처음 켤 때 경고창을 띄우고 `계속`을 눌러야 켜집니다.
- **잠금 상태 줄:** 패널을 열 때와 세션이 시작·끝날 때 `sysadminctl -screenLock status`로 읽습니다(암호 불필요).
  파서는 단위 테스트합니다. 관리 설정이나 iPhone 미러링으로 고정된 경우 "조직에서 관리" 또는 "iPhone 미러링 때문에
  고정"이라고 보여 주고 스위치를 끕니다.
- **메뉴 막대 표시:** Mac이 암호 없이 열리는 동안(B: 잠금 꺼짐, A: 사용자가 ‘안 함’으로 둠)에는 컵 아이콘에 열린 자물쇠
  배지를 붙입니다. C는 잠금 자체를 끄지 않으므로 배지를 붙이지 않습니다.
- **다른 기능과의 관계:** ‘디스플레이 켜 두기’를 끄면 유휴 상태에서 디스플레이가 잠들어 잠깁니다. 이 경우 상태 줄의
  첫 행을 ‘잠김’으로 바꿉니다. 디스플레이 끄기 버튼은 ‘암호 요구’가 켜져 있으면 잠근다는 사실을 도움말에 적습니다.

### 5.2 범위와 복원

| 언제 되돌리나 | A | B | C |
| --- | --- | --- | --- |
| 세션 종료 | 알림만 | 암호 창. 취소하거나 자리에 없으면 ‘복원 대기’ | 즉시 자동 |
| 스위치 끄기 | 해당 없음 | 암호 창 | 즉시 자동 |
| 앱 종료 | 알림만 | 종료 전에 암호 창. 취소하면 다음 실행 때 다시 물음 | XPC 연결이 끊기면 도우미가 자동 복원 |
| 앱 비정상 종료 | 다음 실행 때 알림 | 다음 실행 때 가장 먼저 암호 창 | 연결이 끊기는 즉시 도우미가 복원 |
| 도우미 비정상 종료·재시동 | 해당 없음 | 해당 없음 | launchd가 재시작하고 마커를 보고 복원 |

- **B의 기록:** 끄기 *전에* 원래 값(`immediate`, `N seconds`, `off`)과 ‘복원 대기’ 표시를 `UserDefaults`에 씁니다.
  되돌리기 전에 현재 값을 다시 읽어, 사용자가 시스템 설정에서 이미 바꿨다면 그 값을 존중하고 대기만 해제합니다.
  암호는 의사 터미널(pty)로 `sysadminctl -password -`에 한 번 전달합니다. 명령줄 인자로 넘기면 프로세스 목록과 보안
  감사 로그에 남기 때문입니다. 전달한 뒤 메모리에서 지웁니다.
- **C의 기록:** 도우미가 값을 쓰기 *전에* 원래 상태(키 없음, `true`, `false`)를 root 소유 마커 파일
  (`/Library/Application Support/Open Caffeine/`)에 남깁니다. 복원이 확인되면 마커를 지웁니다. 덮개 모드의
  `SleepHelperCore`와 같은 규칙입니다. 여러 연결이 잡고 있으면 마지막 연결이 놓을 때 복원하고, 실패하면 될 때까지
  다시 시도합니다.
- **C의 범위:** ‘세션 중’(기본)과 ‘항상’(Open Caffeine이 실행 중인 동안) 두 가지입니다. 어느 쪽이든 앱이 종료되면
  복원합니다. ‘전원 연결 시’는 이 기능과 상관이 적어 넣지 않았습니다.

### 5.3 보안

- **A:** 바꾸는 것이 없습니다.
- **B:** Mac 앞에 있는 사람과, 같은 네트워크에서 화면 공유 권한이 있는 사람이 암호 없이 세션을 쓸 수 있습니다.
  앱이 로그인 암호를 다룹니다. 무인 복원은 불가능합니다.
- **C:** 원격 연결을 끊은 뒤에도 Mac이 풀린 채로 남습니다. 앞에 앉은 사람이 그대로 쓸 수 있습니다. 화면 공유를 쓰지
  않는 Mac에는 영향이 없습니다. root 도우미가 할 수 있는 일이 하나(`RestoreMachineState` 쓰기·복원) 늘어나므로,
  README의 "도우미가 할 수 있는 일" 목록과 보안 검토를 함께 갱신해야 합니다.
- 공통: 자물쇠 배지와 주황색 문구로 상태를 숨기지 않고, 처음 켤 때 "믿을 수 있는 장소의 Mac에서만"이라고 경고합니다.

### 5.4 현지화

앱은 아직 영어 전용입니다(문자열 하드코딩). 시안의 문구는 영어를 키로 하는 String Catalog에 그대로 옮길 수 있게
영·한 쌍으로 적었습니다([`copy.md`](copy.md)). 열려 있는 현지화 PR이 들어오면 그 위에 한국어를 추가하면 됩니다.
`SettingsGroupLabel`이 그룹 제목을 대문자로 바꾸므로, 한국어 그룹 제목에는 "Mac"을 넣지 않았습니다(‘MAC’이 됨).

## 6. 추천

**C안을 구현하고, A안의 상태 줄과 시스템 설정 안내를 함께 넣는 것**을 추천합니다(시안 C4의 맨 아래 그룹).

1. 문제의 원인(화면 공유의 상태 복원)을 정확히, 가장 좁게 막습니다.
2. 사용자 암호를 받지도 저장하지도 않습니다. 원칙을 지키는 방법 가운데 **복원 요구(세션 종료·앱 종료·크래시)를
   모두 자동으로 지킬 수 있는 유일한 안**입니다.
3. 이미 검토를 네 번 거친 덮개 모드 도우미 구조를 재사용합니다.

B안은 필요해지면 나중에 ‘고급’ 옵션으로 붙일 수 있습니다. A안 단독은 원래 요청(옵션으로 잠금 해제)을 채우지 못합니다.

## 7. 기기에서 확인할 것

구현하기 전에 문제의 Mac에서 아래를 확인해야 합니다. 시스템 설정을 바꾸는 작업이라 시안 단계에서는 하지 않았습니다.
잠겨도 괜찮을 때 진행하세요.

**V1. `RestoreMachineState` 효과 (C안의 전제)**
1. 코드가 읽는 도메인에 그대로 씁니다(구현과 같은 방식).
   ```sh
   echo 'import Foundation
   CFPreferencesSetValue("RestoreMachineState" as CFString, kCFBooleanFalse, "com.apple.RemoteManagement" as CFString,
                         kCFPreferencesAnyUser, kCFPreferencesCurrentHost)
   print(CFPreferencesSynchronize("com.apple.RemoteManagement" as CFString, kCFPreferencesAnyUser, kCFPreferencesCurrentHost))' \
     | sudo swift -
   ```
   보고된 방식(`sudo defaults write /Library/Preferences/com.apple.RemoteManagement RestoreMachineState -bool NO`)도
   따로 시험하면, *모든 호스트* 파일이 반영되는지까지 알 수 있습니다.
2. Mac이 잠긴 상태에서 화면 공유로 접속해 잠금을 풀고 연결을 끊습니다.
3. `ioreg -n Root -d1 | grep IOConsoleLocked`가 `No`이면 성공입니다.
   `log show --last 10m --predicate 'process == "ScreensharingAgent"' | grep -E "restore|lock screen"`에
   `pref set to not restore state`가 보여야 합니다.
4. 되돌리기: 1의 코드에서 `kCFBooleanFalse`를 `nil`로 바꿔 다시 실행합니다(`defaults`로 썼다면
   `sudo defaults delete /Library/Preferences/com.apple.RemoteManagement RestoreMachineState`).

**V2. ‘암호 요구: 안 함’이 ①을 막는지 (B안의 전제)**
`sysadminctl -screenLock off -password -`(터미널에서 암호 입력) → V1의 2·3 반복 →
`sysadminctl -screenLock immediate -password -`로 복원.

**V3. 그 밖에** ‘디스플레이 켜 두기’가 켜진 세션에서 화면 보호기가 시작되지 않는지, ‘안 함’ 상태에서도 ⌃⌘Q가
잠그는지 확인합니다.

## 8. 구현 범위 (C안을 고를 경우)

- `Shared/`: 도우미 XPC 프로토콜에 `setScreenSharingRelockDisabled(_:withReply:)`를 추가합니다.
  설정 읽기·쓰기와 마커를 맡는 `RemoteManagementPrefControl`을 두고, 단위 테스트합니다.
  `SleepHelperCore`의 보유·복원 규칙은 공통화하거나 두 번째 인스턴스로 씁니다.
- 앱: `ScreenSharingRelockController`(덮개 모드처럼 원하는 상태·확인된 상태·요청 중 상태를 추적),
  `ScreenSharingRelockPolicy`, `ScreenLockStatus` 파서, 설정 페이지, 패널 행, 처음 켤 때 경고를 추가합니다.
  새 로직 파일은 커버리지 100%를 지키고, 뷰·NSAlert 껍데기는 제외 목록에 사유와 함께 올립니다.
- 문서: README의 도우미 설명, 수동 QA 목록, CHANGELOG를 갱신합니다.
- 범위 밖: 릴리스, 버전, appcast, 서명·공증.

## 9. 파일

- `prototype/`: 시안 렌더러. `prototype/render.sh`를 실행하면 `images/`와 `copy.md`를 다시 만듭니다. Xcode 26이
  필요합니다. 창을 띄우지 않고 시스템도 건드리지 않습니다.
- `images/`: 시안 32장 (영어·한국어, 일부 다크 모드).
- `copy.md`: 화면 문구 영·한 대조표 (렌더러가 생성).

## 참고

- Apple device-management 스키마 (`com.apple.screensaver`, `TopLevel`):
  https://github.com/apple/device-management/blob/release/mdm/profiles/com.apple.screensaver.yaml
- 프로파일 설치 (macOS 26): https://support.apple.com/guide/mac-help/mh35561/26/mac/26
- 화면 공유 (macOS 26): https://support.apple.com/guide/mac-help/mh14066/26/mac/26
- `RestoreMachineState` 보고 (개인 블로그): https://michaelkupietz.com/prevent-macos-from-locking-screen-when-you-disconnect-screen-sharing/
- `IOPMLib.h` 디스플레이 어서션 설명, QA1340: https://developer.apple.com/library/archive/qa/qa1340/_index.html
