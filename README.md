<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/branding/nubrix-logo-dark.svg">
    <img src="docs/branding/nubrix-logo.svg" alt="Nubrix" width="300">
  </picture>
</h1>

<h3 align="center">The Mac notch, built for developers.</h3>

<p align="center">
  Nubrix shows every Claude Code session in the notch, lets you approve permission requests right there, and takes you to the session that needs you. Your PRs, CI runs, dev servers and clipboard history sit next to music, your calendar, AirPods battery and small everyday alerts. Not a developer? Switch the developer parts off during setup and keep the rest.
</p>

<p align="center">
  Free and open source · Runs locally · Signed and notarized · Works with or without a notch
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#claude-code-setup">Claude Code setup</a> ·
  <a href="#features">Features</a> ·
  <a href="#privacy-and-security">Privacy</a> ·
  <a href="#documentation">Docs</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="#building-and-contributing">Contributing</a>
</p>

<p align="center">
  <a href="https://github.com/murathanbakti/nubrix/actions/workflows/build.yml"><img src="https://github.com/murathanbakti/nubrix/actions/workflows/build.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue.svg" alt="License: GPL-3.0"></a>
  <a href="#requirements"><img src="https://img.shields.io/badge/macOS-14%2B-lightgrey.svg" alt="macOS 14+"></a>
  <a href="https://github.com/murathanbakti/nubrix/releases/latest"><img src="https://img.shields.io/github/v/release/murathanbakti/nubrix" alt="Latest release"></a>
</p>

<p align="center">
  <img src="docs/images/hero.png" alt="The open Nubrix notch on the Claude tab: four sessions marked Needs you, Working, Done and Idle, each with its branch, where it runs, a context bar and a token count, under a header with today's tokens and plan usage" width="100%">
  <br>
  <sub>Images are rendered mockups with sample data. See <a href="docs/images/README.md">docs/images</a>.</sub>
</p>

## Approve Claude Code from the notch

When Claude Code wants to run a command or edit a file, the request drops into the notch with the full command, file or diff. Click **Allow** or **Deny** and keep working. You don't have to find the right terminal tab.

<!-- TODO: put a short screen recording here (a Claude Code request landing in the notch and being allowed), above or in place of the image below. -->
<p align="center">
  <img src="docs/images/permission-approval.png" alt="Two permission cards in the notch: a Bash command with Deny and Allow, and a risky recursive delete that needs Allow anyway" width="100%">
</p>

- Nothing is approved automatically. If Nubrix isn't running or you don't answer, Claude Code asks in its own dialog as before.
- Risky requests such as `rm -rf`, `sudo` or force pushes need a second "Allow anyway" click.
- Every session shows as Needs you, Working, Done or Idle, and a click brings you to it.

To set it up, see [Install](#install) and [Claude Code setup](#claude-code-setup). More detail: [Approve permission requests from the notch](#approve-permission-requests-from-the-notch).

## Install

Quick start with Homebrew:

**1. Install.**

```sh
brew tap murathanbakti/tap
brew trust --tap murathanbakti/tap
brew install --cask nubrix
```

**2. Open Nubrix.**

```sh
open -a Nubrix
```

The first launch asks for no permissions. It shows which features will ask later and lets you pick a music source. Each permission is asked the first time you use the feature that needs it.

**3. Connect Claude Code.** Run the hook installer, then merge the snippet it prints into `~/.claude/settings.json`. Nubrix never edits your Claude settings.

```sh
bash /Applications/Nubrix.app/Contents/Resources/nubrix-hooks/scripts/install-hooks.sh
```

**4. Start a new Claude Code session.** It appears in the notch's Claude tab.

More on steps 3 and 4: [Claude Code setup](#claude-code-setup).

### Other ways to install

Install script. It verifies the checksum and code signature before it installs:

```sh
curl -fsSL https://raw.githubusercontent.com/murathanbakti/nubrix/main/scripts/install.sh | bash
```

From source (Xcode 26 or later):

```sh
git clone https://github.com/murathanbakti/nubrix.git
cd nubrix
scripts/install-local.sh --open
```

Releases from 0.1.1 on are signed with a Developer ID and notarized by Apple, so macOS opens them without a warning. Options, checks and signing your own build: [docs/nubrix/INSTALL.md](docs/nubrix/INSTALL.md).

## Claude Code setup

Nubrix learns about your sessions through Claude Code hooks. The quick start above is the short version. Here is what each step does.

**1. Install the hook scripts** with the command from step 3 of the quick start. From a source checkout, run `scripts/install-hooks.sh` (`scripts/install-local.sh` already does). The installer verifies the app's signature and copies `nubrix-hook`, `nubrix-permission`, `nubrix-statusline` and `notchctl` to `~/.config/nubrix/bin/` as read-only files, outside any repository, so neither Claude nor a `git pull` can change what your hooks run ([why](docs/nubrix/CLAUDE-CODE.md#why-sealed-copies)). Run it again after every Nubrix update. Settings, Claude Code shows the same command with a Copy button.

**2. Merge the printed snippet into `~/.claude/settings.json`.** It has the exact paths for your machine. It adds the same hook block for SessionStart, UserPromptSubmit, PreToolUse, PostToolUse, PostToolUseFailure, PermissionRequest, PermissionDenied, Notification, Stop, StopFailure and SessionEnd, a `statusLine` and some `permissions.deny` rules.

<details>
<summary>What the snippet looks like (shortened)</summary>

```json
{
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command", "command": "~/.config/nubrix/bin/nubrix-hook", "async": true, "timeout": 5 } ] }
    ],
    "Stop": [
      { "hooks": [ { "type": "command", "command": "~/.config/nubrix/bin/nubrix-hook", "async": true, "timeout": 5 } ] }
    ]
  },
  "statusLine": { "type": "command", "command": "~/.config/nubrix/bin/nubrix-statusline" },
  "permissions": {
    "deny": [
      "Edit(~/.config/nubrix/**)", "Write(~/.config/nubrix/**)",
      "Edit(~/.config/nubrix-run/**)", "Write(~/.config/nubrix-run/**)",
      "Read(~/.config/nubrix-run/**)"
    ]
  }
}
```

</details>

- The `permissions.deny` rules keep Claude from editing the scripts or reading Nubrix's local token. They are added to your existing list.
- If you already use a status line, call `nubrix-statusline` from it, or pipe its input to both.
- The `PermissionRequest` block also holds the `nubrix-permission` hook for [notch approvals](#approve-permission-requests-from-the-notch). Leave it out to keep Claude Code's own permission dialogs only.

**3. Start a new Claude Code session.** It appears in the notch's Claude tab. The info button there says "All connected", or lists what is missing with a one-line fix.

The event hooks are asynchronous, time out quickly and always exit 0, so they never block Claude Code. If Nubrix is not running, they do nothing. To try it without touching your settings, load the status-only [plugin](docs/nubrix/CLAUDE-CODE.md#plugin-status-only-source-checkout) from a source checkout.

## Features

### Every Claude Code session at a glance

See which session is waiting for you without checking every tab.

- Each session shows as **Needs you**, **Working**, **Failed**, **Done** or **Idle**, with the most urgent first.
- Every row shows the project, git branch and where the session runs: the Claude desktop app, Terminal, iTerm, Ghostty, Warp, VS Code, Cursor, Zed and more.
- A context bar and token count show how full each session is.
- With GitHub connected, a chip shows your PR for the session's branch and its CI result. Click the chip to open the PR.
- Works with the Claude Code CLI, the Claude desktop app and the VS Code extension.

### Approve permission requests from the notch

When Claude Code asks to run a command or edit a file, the request appears in the notch with the full command, file or diff, and **Allow** and **Deny**.

- Allow needs a real mouse click after the card has been on screen briefly. Risky requests, such as `rm -rf`, `sudo`, force pushes or writes to sensitive files, need a second "Allow anyway" click.
- Nothing is approved automatically. If Nubrix is not running, the screen is locked or no answer arrives in time, Claude Code asks in its own dialog as before.
- The hook trusts only a reply that the running Nubrix signs with an HMAC over a fresh nonce.
- Claude's own questions and plan approvals stay in Claude.

Rules, risk flags and wait times: [docs/nubrix/CLAUDE-CODE.md](docs/nubrix/CLAUDE-CODE.md#approving-permissions-from-the-notch).

### Jump straight to the session

Click a session row, or a Claude banner on the closed notch, and Nubrix opens that exact session.

- A Claude desktop app session opens in Claude.
- In Terminal, iTerm or Ghostty 1.4 or later, the session's own tab comes to the front. macOS asks once whether Nubrix may control the app.
- In Ghostty 1.3, Nubrix picks the tab by its working directory, and only if exactly one tab has it. Older Ghostty is brought to the front.
- In Warp (recent builds), the session's own tab comes to the front. No permission is needed.
- Other terminals and editors are brought to the front.

[How it works](docs/nubrix/CLAUDE-CODE.md#opening-a-session).

### Plan usage and context

- Your 5-hour session and weekly plan usage as percentages, in the Claude tab and on a Home tab card next to the music player.
- The numbers come from `claude /usage`, a local command that uses no tokens. It needs a Claude subscription and a signed-in Claude CLI.
- Today's tokens and estimated cost, marked `~` because they come from list prices.
- Alerts when a session's context passes 85%, and when plan usage passes 80% and 95%.

<p align="center">
  <img src="docs/images/home.png" alt="The open Nubrix notch on the Home tab with the music player and the Claude plan usage card" width="100%">
</p>

Sources, limits and what is stored: [docs/nubrix/CLAUDE-CODE.md](docs/nubrix/CLAUDE-CODE.md#usage-context-and-cost).

### Banners on the closed notch

A session that finishes, fails or needs you shows a short banner on the closed notch and lands in the inbox. Banners also appear for `notchctl` messages, GitHub events, new screenshots and upcoming meetings.

<p align="center">
  <img src="docs/images/closed-notch.png" alt="Closed-notch states: Claude working, session Done and Needs you banners, a notchctl banner, a GitHub review request, a screenshot banner and a meeting countdown" width="100%">
</p>

### Vitrin: clipboard and screenshot history

What you copy, and every new screenshot, stays within reach. Open it from its tab or with Control-Option-V.

- Images, text, links and screenshots appear as cards, with filters, search and keyboard navigation.
- Nubrix detects JSON, Base64, URL-encoded text, timestamps, colors, UUIDs and the language of code snippets. Each card gets one-click actions, such as copying pretty or minified JSON.
- Text that looks like a credential is never stored: private keys, `sk-` keys, GitHub, AWS and Slack tokens, JWTs, `Bearer` tokens and long random strings.
- Nothing is stored while a password manager or another app you exclude is in front.
- History expires after 30 days by default, and pinned items stay. The panel is hidden from screen sharing by default.
- History is encrypted on disk with AES-GCM. The key is in your login keychain, and search runs on an index that lives in memory only. [What is and is not covered](docs/nubrix/PRIVACY-AND-SECURITY.md#encryption).

<p align="center">
  <img src="docs/images/vitrin.png" alt="The Vitrin tab with filter chips and cards for a screenshot, pinned JSON with its actions menu, a link, a Swift snippet and a color" width="100%">
</p>

<details>
<summary>The Vitrin panel</summary>
<p align="center">
  <img src="docs/images/vitrin-panel.png" alt="The Vitrin showcase panel with search and rows of images, text and links, and the Space preview of a JSON item with its copy actions" width="100%">
</p>
</details>

### Dev tab and notchctl

- `notchctl` puts a banner on the notch from any script: `gh run watch && notchctl notify "CI green"`. It needs only `bash` and `curl`.
- The Dev tab keeps your last notifications and shows which localhost ports are listening. Common dev ports are watched by default, and you can edit the list. Click an HTTP port to open it.

```sh
~/.config/nubrix/bin/notchctl notify "Build done" --title api --style success
~/.config/nubrix/bin/notchctl ping
```

<p align="center">
  <img src="docs/images/dev-servers.png" alt="The Dev tab on the Servers switch with listening localhost ports, and on the Notifications switch with notchctl entries" width="100%">
</p>

Styles, duration and adding it to your `PATH`: [cli/README.md](cli/README.md). `notchctl` needs the Dev tab to be on.

### GitHub integration

- The Dev tab's GitHub view shows three columns: PRs waiting for your review, your open PRs (CI, review decision, conflicts, draft) and recent Actions runs.
- Banners tell you when someone requests your review, your PR's CI turns red or green, a conflict appears, or a workflow fails on a default branch, on one of your PR or Claude session branches, or in a run you started.
- Nubrix only reads. It uses a fine-grained token you create for the repositories you choose (Settings, GitHub, "Create token on GitHub"), with read access to Metadata, Pull requests, Actions, Commit statuses and optionally Checks.
- The token lives in the macOS Keychain and goes only to `api.github.com`. Nubrix never uses your `gh` login or SSH keys, which can write.

<p align="center">
  <img src="docs/images/dev-github.png" alt="The Dev tab on the GitHub switch with review requests, my PRs and recent Actions runs" width="100%">
</p>

Requests, polling and why this kind of token: [docs/nubrix/GITHUB.md](docs/nubrix/GITHUB.md).

### Notifications from other apps

Optional and off by default. Pick the apps, such as WhatsApp, Slack or Mail. Nubrix can show their notifications, their unread counts, or both, each with its own switch.

**Notifications** need Full Disk Access, because macOS has no public way to read other apps' notifications. A short guide walks you through granting it, and "Quit & Reopen" brings you back to where you started.

- New notifications appear on the closed notch and in the Notifications tab, which keeps the last 50.
- A notification shows as one line beside the notch. It disappears after 6 seconds and opens the app when clicked. New messages from the same chat update the line and its counter instead of opening a new one.
- The tab groups notifications by conversation (the default), by app, or not at all. A group shows the newest message and "+N"; click it to see them all, or clear the whole group with its x. A group or channel name, or a mail subject, gets its own small line and is never mixed into the message.
- Only the apps you tick are read, and the list lives in memory only. You can hide message text, and notifications from the app in front are skipped.

**Unread counts** need no permission. "Show unread counts" shows the number on the Dock icon of each ticked app that is running.

- Counts are kept in memory and never added to the inbox.
- How they are read, including the private macOS interface they use: [Privacy and security](docs/nubrix/PRIVACY-AND-SECURITY.md#unread-counts-dock-badges).

<p align="center">
  <img src="docs/images/notifications.png" alt="The Notifications tab listing a WhatsApp, a Slack and a Mail notification with app filters, two closed-notch banners, and the Other apps settings next to the Full Disk Access guide" width="100%">
</p>

### Everyday alerts and device batteries

Small one-line alerts beside the notch for a few seconds. Each has its own switch in Settings, Everyday, and all are on by default:

- **AirPods and other devices.** When AirPods, Beats, a Magic Mouse, Keyboard or Trackpad connects, the alert shows its battery (left, right and case for AirPods), and again once when it drops to 20% or less. The battery menu in the notch lists every connected device. macOS asks for Bluetooth access the first time.
- **Where sound plays.** "Sound plays on AirPods Pro" when the output moves to headphones, speakers or a display.
- **Drives and memory cards.** The name and free space when one is connected, with an Eject button, and a note when it is safe to unplug.
- **Microphone and camera.** An alert when an app starts using the microphone or a camera, with the app's name on macOS 14.2 and later. Nubrix only reads whether they are in use and records nothing.
- **Internet.** "You're offline" when the connection drops and "Back online" when it returns.
- **Screen sharing.** "Screen is shared" (with "Notch hidden" or "Notch visible") when another app starts sharing or recording your screen, or when it is mirrored to an AirPlay display or TV. Tap it to open Controls. Nubrix only asks macOS whether someone is watching; it never captures the screen.

None of this needs an account or leaves your Mac. [How each one is read](docs/nubrix/PRIVACY-AND-SECURITY.md#device-batteries-and-everyday-alerts).

### Controls

The Controls tab, next to Home, puts the everyday switches in one place. Hide it in Settings, Tabs if you do not want it.

- **Quick toggles and levels.** Five round switches like on an iPhone: Wi-Fi, Bluetooth, Sound (mute), Mic (mute) and Mirroring. Mirroring is lit while your screen is mirrored to another display or an AirPlay TV; macOS has no way for apps to start AirPlay, so the button opens Displays settings, where you start or stop it. Wi-Fi and Bluetooth also open their list on the right. Under them three Control Center style capsule sliders: volume, brightness and keyboard light. Drag anywhere to set a level, click to jump; tap the speaker to mute. A slider that cannot work on your Mac is dimmed and says "Not available". Brightness follows the display macOS can control, so with an external main display it moves the built-in screen. Dragging never shows the volume or brightness HUD. Muting the microphone sets its level to 0 and brings it back when you switch it on again; if the microphone does not allow changing its level, the Mic switch is dimmed.
- **Devices.** A switcher for Wi-Fi, Bluetooth, Output and Input, and Drives while a drive is connected. Wi-Fi shows the current network with its IP address and signal, and other networks nearby; click an open network to join it, a secured one opens Wi-Fi settings (Nubrix never asks for or stores passwords). macOS treats network names as location data, so names appear only after you click "Show network names" and allow Location; nothing asks for it before that. Click a row to pick where sound plays or records; the selected device has an accent-colored circle and each row says how it is connected (Built-in, Bluetooth, HDMI, USB...). The microphone level slider sits at the top of the Input list ("Fixed" when the microphone does not allow changing it). Bluetooth shows paired devices with their battery (for AirPods-style devices each part: L, R and Case); click a row to connect or disconnect. The Bluetooth switch turns Bluetooth on or off through Nubrix's helper; if your Mac does not allow that, it opens Bluetooth settings instead. Drives and memory cards show their free space and an eject button. The notch is taller on this tab so four rows fit without scrolling.
- **Screen sharing banner.** While your screen is shared, recorded or mirrored, an orange strip under the sliders says so ("Mirroring to Living Room TV" or "Another app can see your screen") and has a "Hide notch" / "Show notch" button for the "Hide from screen recording" setting.
- Tapping a "Sound plays on...", drive or screen sharing alert on the closed notch opens this tab.

<p align="center">
  <img src="docs/images/controls.png" alt="The Controls tab with quick toggles (Wi-Fi, Bluetooth, sound, microphone, mirroring), capsule sliders (volume, brightness, keyboard light), a screen sharing banner and a switcher for Wi-Fi, Bluetooth, sound outputs, inputs and drives" width="100%">
</p>

### Calendar, meetings and mirror

- A calendar sheet drops from the notch, from the date pill or Control-Option-K, with a day panel and quick add.
- A countdown to your next meeting appears on the closed notch. A Join button appears for Zoom, Google Meet, Teams, Webex, Whereby and Slack Huddle links.
- Mirror opens a camera preview from the notch (Control-Option-M).

<p align="center">
  <img src="docs/images/calendar.png" alt="The calendar sheet with the November month grid and the day panel listing today's events" width="100%">
</p>

### Music, HUDs and shelf

The everyday notch features are here too:

- Now playing with controls and a visualizer. The default source, "Any app (Now Playing)", follows whatever plays, browsers included; Apple Music, Spotify and YouTube Music can be picked instead. If Now Playing does not work on your Mac, Nubrix uses Spotify or Apple Music by itself. Synced lyrics are optional.
- Volume, display brightness and keyboard brightness HUDs in the notch (optional).
- A file shelf with drag and drop and AirDrop.

<p align="center">
  <img src="docs/images/music.png" alt="The closed-notch music activity with visualizer, the inline volume HUD, and the open player with a synced lyric line" width="100%">
</p>

<details>
<summary>The shelf</summary>
<p align="center">
  <img src="docs/images/shelf.png" alt="The shelf tab with an AirDrop quick-share zone and four files" width="100%">
</p>
</details>

### Make it yours

- Every feature that needs a permission or controls another app has its own switch in Settings. When a switch is off, Nubrix asks for nothing and runs nothing for that feature. Turning it back on takes effect at once, with no restart.
- In Settings, Tabs, drag the notch tabs into any order and hide the ones you don't use.
- In Settings, Mouse, make the wheel of a USB or Bluetooth mouse scroll the other way while the trackpad keeps natural scrolling. Pick "When a mouse is connected" to have it happen on its own when you plug a mouse in, or "Always". The trackpad and Magic Mouse are never changed.
- Settings, Permissions shows the live status of every permission with a Grant or Open System Settings button. It reads the status without asking, so opening it never shows a system dialog.

<p align="center">
  <img src="docs/images/tabs.png" alt="Settings, Tabs: tabs reordered by drag, Shelf hidden and Notifications greyed out because its feature is off, next to the notch tab bar showing only the visible tabs" width="100%">
</p>

Every switch and where it lives: [docs/nubrix/PERMISSIONS-AND-SETTINGS.md](docs/nubrix/PERMISSIONS-AND-SETTINGS.md#settings).

## Privacy and security

- **Local only.** No account, no analytics and no Nubrix server. Automatic updates through Sparkle are on by default and can be turned off in Settings, About, Updates. The network is used only for GitHub (with your token), the signed update feed on github.com (once a day while automatic checks are on, or when you press Check Now), lyrics (off by default), cover art, and a visualizer animation if you turn off the built-in one. Plan usage is read by running your own `claude` CLI. [Complete list](docs/nubrix/PRIVACY-AND-SECURITY.md#network-use).
- **Encrypted history.** Vitrin encrypts what it stores with AES-GCM. The key is a keychain item that does not sync through iCloud.
- **Sandboxed.** The app runs in the macOS sandbox. The only unsandboxed part is the small helper `NubrixHelper`, which handles keys and brightness, reads plan usage and, when you turn it on, opens the notification database read-only.
- **Sealed hooks.** The scripts Claude Code runs are read-only copies the app itself cannot change. They talk to Nubrix over loopback only, with a random port and token, and they verify Nubrix with an HMAC challenge before trusting an answer.
- **Signed releases.** Releases are built by GitHub Actions and, from 0.1.1 on, signed with a Developer ID and notarized by Apple. The signing key is kept away from the build.

Details: [docs/nubrix/PRIVACY-AND-SECURITY.md](docs/nubrix/PRIVACY-AND-SECURITY.md). To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Permissions

The first launch is one screen of switches and asks only for what you switch on there. Otherwise Nubrix asks for a permission the first time you use a feature that needs it, with a short explanation first:

- Calendars for the calendar and meetings
- Camera for Mirror
- Accessibility for the custom HUDs and for reversing the mouse wheel
- Automation for Spotify, Apple Music, and opening Terminal, iTerm or Ghostty sessions
- Your screenshot folder (read-only) for Vitrin
- Full Disk Access for notifications from other apps
- Bluetooth for the battery of AirPods and other devices (asked once setup is done)

Warp tab jump and Dock badge counts need no permission, and there is no Screen Recording permission. Automation for Music or Spotify is asked only when that source is used: after you choose it, or when Now Playing does not work on your Mac and Nubrix falls back to it.

Settings, Permissions shows the live state of each one. Turning a switch off stops the feature. To take back a permission, use System Settings, Privacy & Security. [Full table](docs/nubrix/PERMISSIONS-AND-SETTINGS.md#permissions).

## Requirements

- macOS 14 Sonoma or later
- Apple silicon or Intel (releases are universal builds)
- Xcode 26 or later to build from source

Intel Macs and Macs without a notch are supported but less tested. [Feedback is welcome](https://github.com/murathanbakti/nubrix/issues). On a Mac without a notch, Nubrix draws the bar at the top of the display. Set its height in Settings, General.

## First launch and Gatekeeper

Releases from 0.1.1 on are notarized and open normally. This section is only for a zip of 0.1.0, or another release that is not notarized, downloaded with a browser.

1. Open Nubrix. macOS says "Nubrix" was blocked or cannot be verified. Click **Done** (**Cancel** on macOS 14 Sonoma). Do **not** click **Move to Trash**: that deletes the app.
2. Open System Settings, Privacy & Security, scroll down to "Nubrix was blocked to protect your Mac" and click **Open Anyway**. Confirm with your admin password or Touch ID, then open Nubrix again and confirm.

You do this once per download. On macOS 14 Sonoma you can instead right-click Nubrix in Finder, choose Open and confirm. Do not turn Gatekeeper off (`spctl --master-disable`): it protects every other app on your Mac. If you verified the download's origin and checksum yourself, `xattr -d com.apple.quarantine /Applications/Nubrix.app` removes the quarantine flag for that one app.

## Updating

Nubrix keeps itself up to date. Both switches below are on by default; turn them off in Settings, About, Updates:

- **Check for updates automatically** asks github.com once a day for a signed update feed.
- **Install updates automatically** (needs the first) downloads in the background and installs when you quit Nubrix.
- **Check Now**, also in the menu bar, looks right away. With the automatic install off, an update is installed only after you confirm it. Either way it is installed only if its EdDSA signature and its Apple Developer ID signature check out.

Only Developer ID releases (Homebrew, the install script, the release zip) update themselves. A source or Debug build shows `git pull && scripts/install-local.sh` instead. Nubrix 0.1.2 and older have no updater, so update those once by hand, with the method you installed with:

```sh
brew upgrade --cask nubrix
```

Or run the install script again. `brew upgrade --cask nubrix` keeps working after you turn Sparkle on. After any update, Nubrix tells you in Settings, About, Updates (and in the notch inbox) if the sealed hook copies in `~/.config/nubrix/bin/` are older than the app's, and shows the `install-hooks.sh` command to refresh them. Only a release that is not notarized (0.1.0), downloaded with a browser, needs the [First launch](#first-launch-and-gatekeeper) step.

## Uninstall

1. First remove the Nubrix entries from `~/.claude/settings.json`: the hooks, `statusLine` and the `permissions.deny` rules for `~/.config/nubrix*`. Otherwise Claude Code keeps trying to run scripts that no longer exist.
2. Quit Nubrix and remove it:
   ```sh
   brew uninstall --cask nubrix
   ```
   `brew uninstall --cask --zap nubrix` also removes `~/.config/nubrix`, `~/.config/nubrix-run`, the app container and preferences. Without Homebrew, delete `/Applications/Nubrix.app` and those same folders by hand.
3. Optional: delete the Keychain item `dev.nubrix.github` (Keychain Access), revoke the GitHub token on github.com, and remove Nubrix from System Settings, Privacy & Security, Full Disk Access if you had granted it.

## Troubleshooting

The most common fixes:

- [macOS says Nubrix cannot be opened](docs/nubrix/TROUBLESHOOTING.md#macos-says-nubrix-cannot-be-opened)
- [No Claude sessions show up](docs/nubrix/TROUBLESHOOTING.md#no-claude-sessions-show-up)
- [Approvals do not appear in the notch](docs/nubrix/TROUBLESHOOTING.md#approvals-do-not-appear-in-the-notch)
- [Claude sign-in needed](docs/nubrix/TROUBLESHOOTING.md#claude-sign-in-needed)
- [Keychain or permission prompts after an update](docs/nubrix/TROUBLESHOOTING.md#keychain-or-permission-prompts-after-an-update)

Everything else, including Vitrin, music, HUDs and notifications from other apps: [docs/nubrix/TROUBLESHOOTING.md](docs/nubrix/TROUBLESHOOTING.md).

## Documentation

| Page | What is in it |
|---|---|
| [Installing Nubrix](docs/nubrix/INSTALL.md) | Every install method, its checks and options, signing your own build |
| [Claude Code integration](docs/nubrix/CLAUDE-CODE.md) | Sealed hooks, opening sessions, usage numbers, notch approvals |
| [GitHub integration](docs/nubrix/GITHUB.md) | Token, requests and polling |
| [notchctl](cli/README.md) | The command-line tool |
| [Permissions and settings](docs/nubrix/PERMISSIONS-AND-SETTINGS.md) | Every permission and every Settings tab |
| [Privacy and security](docs/nubrix/PRIVACY-AND-SECURITY.md) | Network use, sandbox, local endpoint, storage, signing |
| [Troubleshooting](docs/nubrix/TROUBLESHOOTING.md) | Common problems and fixes |
| [Roadmap](docs/nubrix/ROADMAP.md) | What is planned |
| [Changelog](CHANGELOG.md) | What changed in each release |

## Building and contributing

Contributions are welcome: bug reports, fixes, support for more terminals and editors, docs. For anything bigger than a bug fix, open an issue first so we can talk it through. [CONTRIBUTING.md](CONTRIBUTING.md) has the full workflow.

```sh
xcodebuild -project Nubrix.xcodeproj -scheme Nubrix -configuration Debug \
  -derivedDataPath build -destination 'platform=macOS' build
open build/Build/Products/Debug/Nubrix.app
```

Run the unit tests (`NubrixTests`) with:

```sh
scripts/run-tests.sh
```

Tests run inside a Debug build with its own bundle id, `dev.nubrix.app.debug`, so they never touch an installed Nubrix or ask for permissions. CI runs them on every push.

See [CONTRIBUTING.md](CONTRIBUTING.md) for the development workflow, security-sensitive areas and how releases are cut.

## License

GNU General Public License v3.0, see [LICENSE](LICENSE). [NOTICE](NOTICE) states that Nubrix is a modified version of boring.notch, which commit it was forked from and who modified it. `LICENSE`, `NOTICE` and `THIRD_PARTY_LICENSES` are also bundled in the app's Resources.

## Credits

- [boring.notch](https://github.com/TheBoredTeam/boring.notch) by TheBoredTeam and its contributors, the project Nubrix is forked from (GPL-3.0)
- Ideas and selected logic for Vitrin from ClipBoardLine (MIT) and Tendedero (MIT)
- [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter) (BSD-3-Clause)
- Every other bundled or linked dependency, with its copyright line and license, is listed in [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES)

## Disclaimer

Nubrix is an independent project. It is not affiliated with, endorsed by or sponsored by Anthropic. Claude and Claude Code are trademarks of Anthropic.
