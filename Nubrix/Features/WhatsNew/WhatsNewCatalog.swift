import Foundation

struct WhatsNewItem: Equatable, Identifiable {
    let symbol: String
    let title: String
    let body: String
    var id: String { title }
}

struct WhatsNewNotes: Equatable {
    let title: String
    let items: [WhatsNewItem]
    let footer: String?
    /// Settings tab the primary button opens. `nil` hides the primary button.
    let actionTab: SettingsTab?
    let actionTitle: String?
}

enum WhatsNewCatalog {
    static let notes: [String: WhatsNewNotes] = [
        "0.5.0": WhatsNewNotes(
            title: "What's new in Nubrix 0.5.0",
            items: [
                WhatsNewItem(
                    symbol: "paintpalette",
                    title: "Themes",
                    body: "Give the notch your own look in Settings, Theme. Pick a solid color, a gradient or a frosted blur, and make it as transparent as you like."),
                WhatsNewItem(
                    symbol: "textformat",
                    title: "Text and icon colors",
                    body: "Choose light or dark text, icons that match your text, your accent or any color, and an accent just for the theme."),
                WhatsNewItem(
                    symbol: "square.grid.2x2",
                    title: "Eight built-in themes",
                    body: "Classic, Graphite, Midnight, Aurora, Frosted, Glass Light, Clear and Paper. Save your own and switch any time."),
                WhatsNewItem(
                    symbol: "rectangle.on.rectangle",
                    title: "Side panels follow along",
                    body: "Side panels and the Vitrin panel use your theme too. The closed notch stays black unless you turn it on."),
            ],
            footer: "Classic is the default, so nothing changes until you pick a theme.",
            actionTab: .theme,
            actionTitle: "Open Theme Settings"),
        "0.6.0": WhatsNewNotes(
            title: "What's new in Nubrix 0.6.0",
            items: [
                WhatsNewItem(
                    symbol: "computermouse",
                    title: "Reverse your mouse wheel",
                    body: "Settings has a new Mouse tab. Make a USB or Bluetooth mouse scroll the other way while your trackpad keeps natural scrolling."),
                WhatsNewItem(
                    symbol: "cable.connector",
                    title: "Automatic when a mouse is plugged in",
                    body: "Choose \"When a mouse is connected\" and Nubrix flips the wheel as soon as it sees a mouse, and stops when you unplug it. \"Always\" covers mice Nubrix can't detect."),
                WhatsNewItem(
                    symbol: "rectangle.and.hand.point.up.left",
                    title: "Trackpad and Magic Mouse stay the same",
                    body: "Only the wheel is flipped, so trackpad and Magic Mouse gestures keep the macOS direction. Horizontal scrolling follows along unless you turn it off."),
            ],
            footer: "It's off until you pick a mode, and it needs Accessibility for Nubrix.",
            actionTab: .mouse,
            actionTitle: "Open Mouse Settings"),
        "0.7.1": WhatsNewNotes(
            title: "What's new in Nubrix 0.7.1",
            items: [
                WhatsNewItem(
                    symbol: "bubble.left.and.text.bubble.right",
                    title: "T3 Code threads in the notch",
                    body: "Turn it on in Settings, T3 Code, and your T3 Code threads join your Claude Code sessions in the Agents tab, with the same banners. Click one to open it in T3 Code."),
                WhatsNewItem(
                    symbol: "text.viewfinder",
                    title: "Copy text from images",
                    body: "Right-click a screenshot or copied image in Vitrin and choose Copy text. The text is read on your Mac and never leaves it."),
                WhatsNewItem(
                    symbol: "speedometer",
                    title: "Animation duration",
                    body: "A new slider in Settings, Appearance makes the notch open, close and switch tabs faster or slower, from 0.5× to 2×."),
                WhatsNewItem(
                    symbol: "camera.metering.center.weighted",
                    title: "Centered with many tabs",
                    body: "With six or more tabs, the black cutout in the open notch now stays centered on the camera."),
            ],
            footer: "T3 Code stays off until you turn it on, and Nubrix only reads your threads. 1× keeps the notch's current timing.",
            actionTab: .t3Code,
            actionTitle: "Open T3 Code Settings"),
        "0.8.0": WhatsNewNotes(
            title: "What's new in Nubrix 0.8.0",
            items: [
                WhatsNewItem(
                    symbol: "wand.and.stars",
                    title: "Gemini Antigravity usage",
                    body: "See your 5-hour and weekly Gemini quota on the Home tab and Agents header via agy usage --json, with threshold alerts and a new Antigravity tab in Settings."),
                WhatsNewItem(
                    symbol: "magnifyingglass",
                    title: "Spotlight-style Vitrin search",
                    body: "Opening the Vitrin panel now focuses the search bar right away so you can start typing immediately, press Return to copy or Escape to close."),
            ],
            footer: "Run agy login once in a terminal to show live Gemini quota. If agy isn't installed, the Gemini card stays hidden.",
            actionTab: .antigravity,
            actionTitle: "Open Antigravity Settings"),
    ]

    static func notes(for version: String) -> WhatsNewNotes? { notes[version] }

    /// The newest notes at or below `current` that are newer than `lastSeen`, so a user
    /// who skips a version (0.4.0 straight to 0.5.1) still sees the 0.5.0 notes.
    /// `lastSeen == nil` means any notes at or below `current`.
    static func latestNotes(upTo current: String, after lastSeen: String?) -> WhatsNewNotes? {
        notes.keys
            .filter { version in
                guard compare(version, current) != .orderedDescending else { return false }
                guard let lastSeen else { return true }
                return compare(version, lastSeen) == .orderedDescending
            }
            .max { compare($0, $1) == .orderedAscending }
            .flatMap { notes[$0] }
    }

    /// Numeric comparison of dotted versions ("0.10.0" > "0.9.1"; missing parts count as 0).
    static func compare(_ a: String, _ b: String) -> ComparisonResult {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l < r ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }
}

enum WhatsNewPolicy {
    static func shouldShow(currentVersion: String, lastSeenVersion: String?, isFirstLaunch: Bool, hasNotes: Bool) -> Bool {
        guard !isFirstLaunch, hasNotes else { return false }
        return lastSeenVersion != currentVersion
    }
}
