# Changelog

All notable changes to Nubrix. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Other media sources under the music player in the Home tab. When more than one app has media, for example music in one app and a video in Chrome, the player still shows what macOS is playing and up to three other apps get a thin row below it, playing ones first. Click a row to switch to that app. Apple Music, Spotify and Kaset rows also get their own previous, play or pause and next buttons. Other apps, such as browsers, get no buttons, because macOS only sends media commands to the app that is currently Now Playing. It works with the Any app (Now Playing) source and can be turned off in Settings, Media, Show other media sources.

### Security

- New Apple Events temporary exception for Kaset (`com.sertacozercan.Kaset`), so the buttons on its row can send play, pause, next and previous. macOS asks for Automation access the first time.

## [0.7.1] - 2026-12-21

### Fixed

- The What's New window had no notes for 0.7.0, so it did not open after the update, and Settings, About still showed the 0.6.0 notes. It now covers T3 Code threads, Copy text, the Animation duration slider and the centered cutout, and opens once after updating to 0.7.1, also for anyone who already updated to 0.7.0.

## [0.7.0] - 2026-12-21

### Added

- An Animation duration slider in Settings, Appearance, Notch. It makes the notch open, close and switch tabs faster or slower, from 0.5× to 2×. The default, 1×, keeps the current timing. Panels that open from the notch follow the same setting. Banners and HUDs keep their own speed.
- Copy text on image clips in Vitrin, in the notch's Vitrin tab and in the Vitrin panel. Right-click a screenshot or copied image and choose Copy text to put the text in it on the clipboard. The text is read on your Mac with Apple's Vision framework, and nothing leaves the device. It is not saved in Vitrin, and text that looks like a credential is marked as concealed so clipboard managers skip it. If the image has no text, Nubrix beeps and leaves the clipboard as it was.
- T3 Code threads in the notch. Turn it on in Settings, T3 Code, and the threads of the T3 Code app on this Mac show up in the Agents tab next to your Claude Code sessions as Needs you, Working, Failed, Done or Idle, with the same banners and notifications. Click a thread to open it in T3 Code. Nubrix only reads them with a read-only token and never answers or approves anything in T3.

### Fixed

- With six or more tabs in the open notch, the black cutout in the middle of the header sat to the right of the camera housing (about 22 points on a 16-inch MacBook Pro). The tab bar was wider than its half of the header and pushed the cutout over. Both sides of the header now always get the same width, and the tab bar tightens its spacing until it fits, so the cutout stays centered on the camera on every screen size.

## [0.6.2] - 2026-12-14

### Fixed

- When Claude Code asked for several permissions in a row, Allow in the closed notch only worked for the first one. Clicking Allow on the next prompts did nothing, so they had to be answered in the terminal or left to time out. Every prompt in the queue can now be allowed from the notch. As before, Allow is ignored for the first moment after a prompt appears, so a double click can't approve the next one by accident.

## [0.6.1] - 2026-12-11

### Fixed

- A Claude Code session that was closed in the middle of a turn (a closed terminal window, a session deleted or stopped in the desktop app, the app quitting) stayed in the Claude tab as Working, and the notch kept its spinner and count, for up to 12 hours. The hook now also sends the Claude Code process id, and Nubrix drops a session within about a minute after that process exits. Reinstall the hooks with `scripts/install-hooks.sh` to get this.
- The closed notch could keep showing a red icon and a count that never went away. Unread GitHub and notchctl items belong to the Dev tab and are marked read when you open it, so with the Dev tab hidden they could never be read. A source whose tab is hidden no longer adds items, and hiding a tab clears its unread items. Nubrix's own notices, such as updates, are always kept.

## [0.6.0] - 2026-11-25

### Added

- A Mouse tab in Settings that reverses the scroll wheel of a USB or Bluetooth mouse, so the wheel can scroll the other way while your trackpad keeps its direction. Choose Off, When a mouse is connected, or Always. It needs Accessibility, and the Magic Mouse and trackpad are never touched. If a keyboard shows up as a mouse, switch it off in the list of detected mice.

### Fixed

- Nubrix could freeze with the notch open on the Claude tab: the notch stopped opening, closing and responding, CPU stayed at 100%, and Nubrix only quit with Force Quit. The session list's layout never finished. The list no longer uses a lazy layout, which was the part that kept looping.

## [0.5.5] - 2026-11-18

### Fixed

- Dragging clips out of Vitrin, in the notch's Vitrin tab and in the Vitrin panel, often didn't start, or closed the notch or opened the Shelf instead. Cards now drag reliably. Images arrive as a PNG file (Finder, Mail, browsers and chat apps take it), text as text and links as a URL. The screenshot thumbnail in the closed notch drags the same way.

## [0.5.4] - 2026-11-18

### Fixed

- After an update installs, Nubrix checks again a few seconds after it opens (when automatic checks are on). A release that came out right after the one just installed used to wait a day.
- An update that Sparkle got ready but never installed left Nubrix on the old version without a word, and Check Now kept offering that older update. Nubrix now says "Nubrix X wasn't installed" in Settings, About and in the inbox, with Check Now or `brew upgrade --cask nubrix` to try again.
- Update errors read "Update failed: …" instead of "Couldn't check: …", since they also cover installing.

## [0.5.3] - 2026-11-13

### Fixed

- Switching to or from the Controls tab left the tab bar highlighting the previous tab, although the notch showed the new one (since 0.5.2). The highlight now moves with the click.

## [0.5.2] - 2026-11-13

### Fixed

- The Controls tab needed two clicks to open from another tab. The first click now switches to it. This was in every version since 0.4.0.

## [0.5.1] - 2026-11-13

### Fixed

- Permission card on light themes (Paper, Glass Light): the text of a risky command, the risk line, the red "Allow" button text, diff lines and the orange labels used bright colors made for the black notch and were hard to read. Light themes now get darker shades; dark themes, Classic included, look the same as before.
- The What's New window also shows the 0.5.0 notes to anyone who updates from 0.4.0 straight to 0.5.1.

### Security

- Pull requests are checked for dependencies with known vulnerabilities, and the GitHub Actions workflows (including the release and signing one) are audited with zizmor. Dependabot waits a week before proposing a new dependency release; security updates are not delayed.
- `SECURITY.md` now says updates are automatic by default (it said opt-in), matching the README.

## [0.5.0] - 2026-11-13

### Added

- Themes, in a new Settings tab, Theme. The notch background can be a solid color, a two-color gradient (with an angle) or a frosted blur (five materials), each with an opacity slider from clear to solid, and an optional thin border. A live preview shows the look over a sample wallpaper.
  - Text color: Auto, Light or Dark. Icon color: match the text, the accent or any color. Accent: the app accent or one just for the theme.
  - Eight built-in themes: Classic (the default, the notch as before), Graphite, Midnight, Aurora, Frosted, Glass Light, Clear and Paper. Editing any option makes a Custom theme, built-in themes are never changed. Save a look as your own theme, then rename or delete it from its context menu.
  - "Apply to side panels" (on by default) themes the side panels and the Vitrin panel. "Apply to closed notch" (off by default) themes the closed notch too. The part under the camera housing always stays black.
- What's New window, shown once after Nubrix updates to a version with notes (never on a fresh install). Settings, About can open it again.

### Changed

- Text, icons, cards and dividers in the notch tabs (Home, Controls, Notifications, Vitrin, Claude Code, GitHub, Dev, Calendar, Shelf and the HUDs) take their colors from the theme instead of fixed white and black, so light and transparent themes stay readable.
- The notch drops its shadow while a transparent or blurred theme is active, so the shadow doesn't outline the text.

## [0.4.0] - 2026-11-08

### Added

- Controls tab, next to Home, like Control Center on an iPhone. The notch opens taller on this tab (270 instead of 190 points); other tabs keep their size. It can be hidden in Settings, Tabs.
  - Quick toggles: Wi-Fi, Bluetooth, Sound (mute), Mic (mute) and Mirroring. Wi-Fi and Bluetooth also open their list. Muting the microphone sets its level to 0 and restores it.
  - Capsule sliders for volume, display brightness and keyboard light. Dragging never shows the volume or brightness HUD. A slider that cannot work on your Mac says "Not available".
  - Lists for Wi-Fi, Bluetooth, Output, Input and Drives (only while a drive is connected). Click a row to pick where sound plays or records, connect or disconnect a Bluetooth device, or join an open Wi-Fi network; secured networks open Wi-Fi settings and Nubrix never asks for a password. Bluetooth devices show each battery (L, R, Case), also on Output and Input. The microphone level is at the top of the Input list.
  - Tapping a sound output, drive or screen sharing alert on the closed notch opens the tab.
- Bluetooth can be switched on and off from Nubrix (through the helper). If your Mac does not allow it, the switch opens Bluetooth settings.
- Wi-Fi network names need Location access, asked only when you tap "Show network names". Settings, Permissions shows its status.
- Screen sharing alert beside the closed notch ("Screen is shared", with "Notch hidden" or "Notch visible") when another app shares or records your screen or it is mirrored to a display or AirPlay TV. Switch in Settings, Everyday ("When your screen is shared"), on by default. The Controls tab shows an orange banner meanwhile, with Hide notch / Show notch.
- The Mirroring toggle is lit while the screen is mirrored. macOS gives apps no way to start AirPlay, so it opens Displays settings.

### Changed

- Settings, General: "Show on all displays" is now "Show the notch on every display", with a line saying it also covers HDMI, USB-C and AirPlay displays.
- After a display is connected or removed, the notch settles about a second later instead of at once.

### Fixed

- AirPlay screen mirroring should no longer be blocked while Nubrix is running (not yet confirmed on real AirPlay hardware). Nubrix leaves its windows alone while macOS reconfigures the displays, waits until they have been quiet for a second, hides its window layer during the change (at most a few seconds) and never puts a notch window on a display that only mirrors another one.
- Brightness works on Macs whose main display is an external monitor: it controls the built-in screen instead of failing. The brightness keys get the same fix.
- The keyboard light uses the keyboard's real id and sets the level without auto-adjust undoing it. Dragging a slider no longer sends values out of order.

### Removed

- The drop-down cards under the notch for notifications, device batteries and everyday alerts. They show only as one line beside the notch, and the "Style" setting in Settings, Notifications is gone.

### Security

- New entitlement `com.apple.security.personal-information.location` and the Location usage text, so macOS can show Wi-Fi network names. Nothing is asked at launch. Location is not read or stored; Nubrix uses it only to be allowed to read network names.
- Screen sharing detection calls the private SkyLight function `SLSIsScreenWatcherPresent` (falling back to `CGSIsScreenWatcherPresent`) every 2 seconds. It returns only yes or no, needs no permission and works inside the sandbox; nothing is captured, stored or sent. Nubrix never captures the screen.
- Bluetooth on/off uses the private IOBluetooth functions `IOBluetoothPreferenceGetControllerPowerState` and `IOBluetoothPreferenceSetControllerPowerState`, looked up at runtime, only in the unsandboxed helper, which now has a Bluetooth usage description. Only a tap on the Bluetooth switch changes power.

## [0.3.0] - 2026-11-05

### Added

- Everyday alerts, each with its own switch in the new Settings, Everyday tab (all on by default): battery of AirPods, Beats, Magic Mouse, Keyboard and Trackpad when they connect and once at 20% or less; where sound plays when the output changes; drives and memory cards with free space and Eject, and when they can be unplugged; the microphone or a camera turning on, with the app's name on macOS 14.2 and later; losing and getting back internet. The battery menu lists connected devices.
- Notifications from other apps can drop from the notch as an iPhone-style card ("Style" in Settings, Notifications). The card can be turned off so notifications only collect in the tab.
- The Notifications tab groups by conversation, by app or not at all, groups can start collapsed, and each group has a clear button.
- One-screen onboarding, "What do you want in your notch?", with plain switches. It asks only for the permissions of what you switch on, and ends by showing how to open the notch.

### Changed

- New installs start with the developer tabs (Claude Code, Dev, GitHub) off, the song-change preview on and the drop-down notification style. Installs from before keep their settings.
- Automatic update checks and installs are on by default. They can still be turned off in Settings, About, Updates.
- The Now Playing check is retried and no longer remembers a failure, so one slow first launch can't hide "Any app (Now Playing)" for good. When Now Playing really doesn't work, Nubrix uses Spotify (if installed) or Apple Music instead of asking.
- Settings, Media: "Any app (Now Playing)" and a note that explains each music source. The Notch group comes before the Developer group in the Settings sidebar.
- New card design for notifications, device batteries and alerts. The welcome screen shows the current app icon.

### Removed

- The welcome sound on first launch, and the separate "Choose a Music Source" step.

### Security

- New `com.apple.security.device.bluetooth` entitlement and a Bluetooth usage description, for device batteries.

## [0.2.0] - 2026-11-03

### Added

- Opt-in automatic updates with Sparkle 2.10.1 in Settings, About, Updates: check automatically, install automatically, Check Now and the last check time. Nothing is checked or installed until you turn it on. Only Developer ID releases update themselves.
- Gentle reminders for a pending update in the menu bar and the notch inbox, and a reminder when the installed Claude Code hook scripts differ from the app's.

### Changed

- Simplified Settings: a grouped sidebar, a Claude Code tab, Meetings in Calendar, Battery in General, and Mirror, accent and window appearance in Appearance. Dead and placeholder settings were removed.
- Sparkle replaces the notify-only update check. Source and Debug builds never update themselves.

### Removed

- The GitHub-API update checker (`api.github.com` release check) and the helper's Homebrew probe.

### Security

- Signed appcast (`SURequireSignedFeed`), EdDSA verification before extraction and a Developer ID match for every update. One new mach-lookup temporary exception for Sparkle's installer, four new Mach-O files from Sparkle and Sparkle's Downloader service removed from the bundle.

## [0.1.2] - 2026-11-03

### Added

- Click a Claude Code session in Ghostty or Warp and its own tab comes to the front. Ghostty 1.4 or later is matched by terminal device, Ghostty 1.3 by working directory when only one tab has it, and Warp (recent builds) through the link Warp sets for the session, with no permission.
- Opt-in, notify-only update check in Settings, About, Updates, with Check now, Skip this version and an item in the menu bar. It shows the update command for Homebrew, the install script or a source build. Nothing is downloaded or installed.
- Unread counts without Full Disk Access ("Show unread counts", off by default). Nubrix reads the Dock badge number of the running apps you tick.
- Settings, Permissions tab with live status for Accessibility, Full Disk Access, Camera, Calendar, Automation and Paste from Other Apps, and a Grant button for each. Opening it never shows a system dialog.
- Vitrin shows its encryption status, with Retry when the keychain denied access and "Reset history and key".
- Open the exact Claude session from the notch: the Claude desktop app, or the Terminal or iTerm tab.
- Settings, Tabs: reorder the notch tabs and hide the ones you don't use. Every feature that needs a permission or controls another app has its own switch.
- Unit tests (`NubrixTests`), `scripts/run-tests.sh` and a test job in CI.

### Changed

- Nothing is asked at launch. Each permission is asked the first time you use the feature that needs it, and onboarding only lists which features will ask. Camera access is asked when you first open Mirror.
- Nubrix no longer selects Apple Music by itself when Now Playing is unavailable. It asks once which music source to use, and Automation for Music or Spotify is asked after that choice.
- Full Disk Access: "Quit & Reopen" brings you back to where you started with an "Access granted" panel.
- Vitrin history is encrypted at rest with AES-GCM. Search runs on an index in memory and matches substrings, and the SQLite FTS5 index is gone. The key is a keychain item named "Nubrix Vitrin history key"; macOS may ask once to allow access.
- Existing history is encrypted in place on the first start after the update, and the old unencrypted copies are deleted.
- Notifications from the same chat are stacked into one card with the newest message and "+N more".
- New app icon and logo.
- Debug builds and the test host use the bundle id `dev.nubrix.app.debug` and show as "Nubrix Debug", with their own container, preferences and Vitrin folder. `scripts/install-local.sh` signs with a team-based designated requirement, so a grant made by a local build survives a release of the same team.
- Accessibility and Full Disk Access are listed under "Nubrix" in the docs, not under the helper.
- README: quick start, update notes and a CI badge.

### Fixed

- Onboarding no longer restarts when you use "Quit & Reopen" during it.
- Vitrin respects the macOS setting Paste from Other Apps (macOS 15.4 and later). With Ask it shows a "Save Copied Item" pill instead of reading in the background, and with Deny it saves nothing.
- A Debug build no longer reads, prompts for or changes the installed app's Vitrin history and keychain item.
- `install.sh` no longer fails after installing when it reads the signature.
- Scrolling a list no longer starts the notch close gesture.
- Fewer wakeups and redraws while idle.

### Security

- Vitrin history is encrypted at rest. Duplicate detection uses a keyed HMAC, so the database cannot confirm a guess about what you copied. Encryption does not reach every old plaintext copy on an SSD; "Reset history and key" makes remnants unreadable. See [Privacy and security](docs/nubrix/PRIVACY-AND-SECURITY.md#encryption).
- The update check sends no token or cookies, refuses redirects and reads only the release's version number.
- Tab jump passes the terminal device and session folder to AppleScript as parameters, never as script text. A Warp link is opened only in its exact form and only when a Warp app handles it.
- Dock badge counts use private LaunchServices functions looked up at run time. If macOS removes them, the feature turns itself off. Badge text stays in memory. See [Privacy and security](docs/nubrix/PRIVACY-AND-SECURITY.md#unread-counts-dock-badges).
- Hardened the helper's XPC interface and the hook scripts.

## [0.1.1] - 2026-11-02

The first release signed with a Developer ID and notarized by Apple. It opens without a Gatekeeper warning.

### Added

- Developer ID signing and notarization in the release workflow. The build runs without any secret, and a separate job that only `v*` tags can start signs and notarizes the app.
- Notifications from other apps: banners on the closed notch and a Notifications tab with the last 50. It is off by default and needs Full Disk Access, with a short guide for granting it.
- `scripts/setup-release-signing.sh`, which sets up the signing secrets.

### Changed

- The Homebrew cask no longer removes the quarantine flag, and `install.sh` checks the Team ID and notarization of every release after 0.1.0.
- `scripts/install-local.sh` signs with your own Apple Development certificate when one exists, so macOS keeps Keychain access and permissions across rebuilds.
- Release binaries are stripped, and the debug symbols are kept as a workflow artifact.
- The MediaRemote adapter is rebuilt for macOS 14 from a pinned upstream tag.
- Nubrix quits cleanly on SIGTERM and stops the now-playing helper process.
- README images are rendered mockups with sample data.

### Fixed

- Calendar: Nubrix no longer asks for Reminders access, and the calendar selection is honored.
- A crash in onboarding that came from the Reminders request.
- Installing and release fixes found in QA, such as an app left missing when an install failed halfway. See the [QA report](docs/nubrix/QA-2026-11-02-v0.1.1.md).

### Security

- `verify-bundle.sh` allows exactly the expected code files in the release bundle before anything is signed.
- The release workflow gives `GH_TOKEN` only to the release step and rejects partial signing secrets.

## [0.1.0] - 2026-11-01

The first public release. Ad-hoc signed and not notarized, so macOS asks you to approve it the first time ([First launch and Gatekeeper](README.md#first-launch-and-gatekeeper)).

### Added

- Claude Code sessions in the notch: status, project, git branch, where each one runs, context bar, token count and plan usage.
- Permission requests from Claude Code with Allow and Deny in the notch, and a second click for risky commands.
- Sealed hook scripts, installed as read-only copies outside any repository, and a status-only plugin.
- Vitrin, a clipboard and screenshot history with developer insights and a guard against storing credentials.
- `notchctl`, the Dev tab with localhost ports, and the GitHub integration with a fine-grained read-only token.
- Calendar sheet, meeting countdown and Mirror.
- Now playing, HUDs and a file shelf, inherited from boring.notch.
- Install script, Homebrew cask and releases built by GitHub Actions.

### Security

- The app runs in the macOS sandbox. The event server listens on loopback only with a random token, and the hooks verify Nubrix with an HMAC challenge.
- The auto-updater from the upstream project was removed.

[0.7.1]: https://github.com/murathanbakti/nubrix/releases/tag/v0.7.1
[0.7.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.7.0
[0.6.2]: https://github.com/murathanbakti/nubrix/releases/tag/v0.6.2
[0.6.1]: https://github.com/murathanbakti/nubrix/releases/tag/v0.6.1
[0.6.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.6.0
[0.5.5]: https://github.com/murathanbakti/nubrix/releases/tag/v0.5.5
[0.5.4]: https://github.com/murathanbakti/nubrix/releases/tag/v0.5.4
[0.5.3]: https://github.com/murathanbakti/nubrix/releases/tag/v0.5.3
[0.5.2]: https://github.com/murathanbakti/nubrix/releases/tag/v0.5.2
[0.5.1]: https://github.com/murathanbakti/nubrix/releases/tag/v0.5.1
[0.5.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.5.0
[0.4.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.4.0
[0.3.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.3.0
[0.2.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.2.0
[0.1.2]: https://github.com/murathanbakti/nubrix/releases/tag/v0.1.2
[0.1.1]: https://github.com/murathanbakti/nubrix/releases/tag/v0.1.1
[0.1.0]: https://github.com/murathanbakti/nubrix/releases/tag/v0.1.0
