import AppKit
import Foundation

struct AppDefinition: Hashable {
    let canonicalName: String
    let aliases: [String]
    let bundleIdentifiers: [String]
    let fallbackNames: [String]
}

struct WebDestination: Hashable {
    let name: String
    let aliases: [String]
    let url: String
}

final class AppCatalog {
    static let shared = AppCatalog()

    let apps: [AppDefinition] = [
        .init(canonicalName: "Google Chrome", aliases: ["chrome", "google chrome", "browser"], bundleIdentifiers: ["com.google.Chrome"], fallbackNames: ["Google Chrome"]),
        .init(canonicalName: "Safari", aliases: ["safari"], bundleIdentifiers: ["com.apple.Safari"], fallbackNames: ["Safari"]),
        .init(canonicalName: "Firefox", aliases: ["firefox", "mozilla firefox"], bundleIdentifiers: ["org.mozilla.firefox"], fallbackNames: ["Firefox"]),
        .init(canonicalName: "Microsoft Edge", aliases: ["edge", "microsoft edge"], bundleIdentifiers: ["com.microsoft.edgemac"], fallbackNames: ["Microsoft Edge"]),
        .init(canonicalName: "Arc", aliases: ["arc", "arc browser"], bundleIdentifiers: ["company.thebrowser.Browser"], fallbackNames: ["Arc"]),
        .init(canonicalName: "Visual Studio Code", aliases: ["vscode", "vs code", "visual studio code", "code"], bundleIdentifiers: ["com.microsoft.VSCode"], fallbackNames: ["Visual Studio Code"]),
        .init(canonicalName: "Cursor", aliases: ["cursor", "cursor editor"], bundleIdentifiers: [], fallbackNames: ["Cursor"]),
        .init(canonicalName: "Antigravity", aliases: ["antigravity", "google antigravity"], bundleIdentifiers: [], fallbackNames: ["Antigravity", "Antigravity 2.0"]),
        .init(canonicalName: "Antigravity IDE", aliases: ["antigravity ide", "google antigravity ide"], bundleIdentifiers: [], fallbackNames: ["Antigravity IDE"]),
        .init(canonicalName: "Xcode", aliases: ["xcode"], bundleIdentifiers: ["com.apple.dt.Xcode"], fallbackNames: ["Xcode"]),
        .init(canonicalName: "Terminal", aliases: ["terminal", "apple terminal"], bundleIdentifiers: ["com.apple.Terminal"], fallbackNames: ["Terminal"]),
        .init(canonicalName: "iTerm", aliases: ["iterm", "iterm2"], bundleIdentifiers: ["com.googlecode.iterm2"], fallbackNames: ["iTerm", "iTerm2"]),
        .init(canonicalName: "TextEdit", aliases: ["text edit", "textedit", "editor"], bundleIdentifiers: ["com.apple.TextEdit"], fallbackNames: ["TextEdit"]),
        .init(canonicalName: "Finder", aliases: ["finder", "files"], bundleIdentifiers: ["com.apple.finder"], fallbackNames: ["Finder"]),
        .init(canonicalName: "WhatsApp", aliases: ["whatsapp", "what's app"], bundleIdentifiers: ["net.whatsapp.WhatsApp", "net.whatsapp.WhatsAppSMB"], fallbackNames: ["WhatsApp"]),
        .init(canonicalName: "Google Chat", aliases: ["google chat app"], bundleIdentifiers: [], fallbackNames: ["Google Chat"]),
        .init(canonicalName: "GitHub Desktop", aliases: ["github desktop"], bundleIdentifiers: ["com.github.GitHubClient"], fallbackNames: ["GitHub Desktop"]),
        .init(canonicalName: "Slack", aliases: ["slack"], bundleIdentifiers: ["com.tinyspeck.slackmacgap"], fallbackNames: ["Slack"]),
        .init(canonicalName: "Telegram", aliases: ["telegram"], bundleIdentifiers: ["ru.keepcoder.Telegram"], fallbackNames: ["Telegram"]),
        .init(canonicalName: "Discord", aliases: ["discord"], bundleIdentifiers: ["com.hnc.Discord"], fallbackNames: ["Discord"]),
        .init(canonicalName: "Messages", aliases: ["messages", "imessage"], bundleIdentifiers: ["com.apple.MobileSMS"], fallbackNames: ["Messages"]),
        .init(canonicalName: "Mail", aliases: ["mail", "apple mail"], bundleIdentifiers: ["com.apple.mail"], fallbackNames: ["Mail"]),
        .init(canonicalName: "Notes", aliases: ["notes", "apple notes"], bundleIdentifiers: ["com.apple.Notes"], fallbackNames: ["Notes"]),
        .init(canonicalName: "Calendar", aliases: ["calendar", "apple calendar"], bundleIdentifiers: ["com.apple.iCal"], fallbackNames: ["Calendar"]),
        .init(canonicalName: "Reminders", aliases: ["reminders"], bundleIdentifiers: [], fallbackNames: ["Reminders"]),
        .init(canonicalName: "Contacts", aliases: ["contacts", "address book"], bundleIdentifiers: ["com.apple.AddressBook"], fallbackNames: ["Contacts"]),
        .init(canonicalName: "FaceTime", aliases: ["facetime", "face time"], bundleIdentifiers: ["com.apple.FaceTime"], fallbackNames: ["FaceTime"]),
        .init(canonicalName: "Preview", aliases: ["preview"], bundleIdentifiers: ["com.apple.Preview"], fallbackNames: ["Preview"]),
        .init(canonicalName: "Photos", aliases: ["photos", "apple photos"], bundleIdentifiers: ["com.apple.Photos"], fallbackNames: ["Photos"]),
        .init(canonicalName: "Music", aliases: ["music", "apple music"], bundleIdentifiers: ["com.apple.Music"], fallbackNames: ["Music"]),
        .init(canonicalName: "Maps", aliases: ["maps", "apple maps"], bundleIdentifiers: ["com.apple.Maps"], fallbackNames: ["Maps"]),
        .init(canonicalName: "Calculator", aliases: ["calculator", "calc"], bundleIdentifiers: ["com.apple.calculator"], fallbackNames: ["Calculator"]),
        .init(canonicalName: "System Settings", aliases: ["system settings", "settings"], bundleIdentifiers: ["com.apple.systempreferences"], fallbackNames: ["System Settings"]),
        .init(canonicalName: "Activity Monitor", aliases: ["activity monitor"], bundleIdentifiers: ["com.apple.ActivityMonitor"], fallbackNames: ["Activity Monitor"]),
        .init(canonicalName: "Spotify", aliases: ["spotify"], bundleIdentifiers: ["com.spotify.client"], fallbackNames: ["Spotify"]),
        .init(canonicalName: "Zoom", aliases: ["zoom", "zoom workplace"], bundleIdentifiers: ["us.zoom.xos"], fallbackNames: ["zoom.us", "Zoom Workplace"]),
        .init(canonicalName: "Microsoft Teams", aliases: ["teams", "microsoft teams"], bundleIdentifiers: [], fallbackNames: ["Microsoft Teams"]),
        .init(canonicalName: "Microsoft Word", aliases: ["word", "microsoft word"], bundleIdentifiers: ["com.microsoft.Word"], fallbackNames: ["Microsoft Word"]),
        .init(canonicalName: "Microsoft Excel", aliases: ["excel", "microsoft excel"], bundleIdentifiers: ["com.microsoft.Excel"], fallbackNames: ["Microsoft Excel"]),
        .init(canonicalName: "Microsoft PowerPoint", aliases: ["powerpoint", "power point"], bundleIdentifiers: ["com.microsoft.Powerpoint"], fallbackNames: ["Microsoft PowerPoint"]),
        .init(canonicalName: "Notion", aliases: ["notion"], bundleIdentifiers: [], fallbackNames: ["Notion"])
    ]

    let webDestinations: [WebDestination] = [
        .init(name: "Google Chat", aliases: ["google chat", "chat"], url: "https://chat.google.com"),
        .init(name: "GitHub", aliases: ["github", "git hub"], url: "https://github.com"),
        .init(name: "Gmail", aliases: ["gmail", "google mail"], url: "https://mail.google.com"),
        .init(name: "Google Drive", aliases: ["google drive", "drive"], url: "https://drive.google.com"),
        .init(name: "Google Calendar", aliases: ["google calendar"], url: "https://calendar.google.com"),
        .init(name: "Google Docs", aliases: ["google docs", "docs"], url: "https://docs.google.com"),
        .init(name: "Google Sheets", aliases: ["google sheets", "sheets"], url: "https://sheets.google.com"),
        .init(name: "Google Slides", aliases: ["google slides", "slides"], url: "https://slides.google.com"),
        .init(name: "Google Search", aliases: ["google", "google search"], url: "https://www.google.com"),
        .init(name: "YouTube", aliases: ["youtube"], url: "https://www.youtube.com"),
        .init(name: "WhatsApp Web", aliases: ["whatsapp web"], url: "https://web.whatsapp.com"),
        .init(name: "ChatGPT", aliases: ["chatgpt", "chat gpt"], url: "https://chatgpt.com"),
        .init(name: "Gemini", aliases: ["gemini", "google gemini"], url: "https://gemini.google.com"),
        .init(name: "Claude", aliases: ["claude"], url: "https://claude.ai"),
        .init(name: "LinkedIn", aliases: ["linkedin", "linked in"], url: "https://www.linkedin.com"),
        .init(name: "X", aliases: ["x", "twitter"], url: "https://x.com"),
        .init(name: "Figma", aliases: ["figma"], url: "https://www.figma.com")
    ]

    func definition(for spokenName: String) -> AppDefinition? {
        let normalized = normalize(spokenName)
        return apps.first { app in
            normalize(app.canonicalName) == normalized || app.aliases.contains { normalize($0) == normalized }
        }
    }

    func webDestination(for spokenName: String) -> WebDestination? {
        let normalized = normalize(spokenName)
        return webDestinations.first { destination in
            normalize(destination.name) == normalized || destination.aliases.contains { normalize($0) == normalized }
        }
    }

    @MainActor
    func openOrActivate(_ spokenName: String) throws {
        if let definition = definition(for: spokenName) {
            for bundleID in definition.bundleIdentifiers {
                if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
                    running.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
                    return
                }
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                    openApplication(at: url)
                    return
                }
            }

            for name in definition.fallbackNames {
                if let running = NSWorkspace.shared.runningApplications.first(where: { normalize($0.localizedName ?? "") == normalize(name) }) {
                    running.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
                    return
                }
                if let url = locateApplication(named: name) {
                    openApplication(at: url)
                    return
                }
            }
        }

        if let running = NSWorkspace.shared.runningApplications.first(where: { normalize($0.localizedName ?? "") == normalize(spokenName) }) {
            running.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
            return
        }
        if let url = locateApplication(named: spokenName) {
            openApplication(at: url)
            return
        }
        throw MajestyError.appNotFound(spokenName)
    }

    @MainActor
    func openURL(_ url: URL, in spokenName: String) throws {
        guard let appURL = applicationURL(for: spokenName) else { throw MajestyError.appNotFound(spokenName) }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: config) { _, _ in }
    }

    @MainActor
    func quit(_ spokenName: String) throws {
        let definition = definition(for: spokenName)
        let possibleNames = Set(([definition?.canonicalName, spokenName] + (definition?.fallbackNames ?? [])).compactMap { $0 }.map(normalize))
        let possibleBundles = Set(definition?.bundleIdentifiers ?? [])
        if let running = NSWorkspace.shared.runningApplications.first(where: {
            if let id = $0.bundleIdentifier, possibleBundles.contains(id) { return true }
            return possibleNames.contains(normalize($0.localizedName ?? ""))
        }) {
            running.terminate()
            return
        }
        throw MajestyError.appNotFound(spokenName)
    }

    func canonicalName(for spokenName: String) -> String {
        definition(for: spokenName)?.canonicalName ?? spokenName
    }

    private func normalize(_ value: String) -> String {
        value.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    @MainActor
    private func openApplication(at url: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in }
    }

    private func applicationURL(for spokenName: String) -> URL? {
        if let definition = definition(for: spokenName) {
            for bundleID in definition.bundleIdentifiers {
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) { return url }
            }
            for name in definition.fallbackNames {
                if let url = locateApplication(named: name) { return url }
            }
        }
        return locateApplication(named: spokenName)
    }

    private func locateApplication(named rawName: String) -> URL? {
        let fm = FileManager.default
        let wanted = normalize(rawName.replacingOccurrences(of: ".app", with: ""))
        let roots = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        ]

        for root in roots {
            guard let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in enumerator {
                guard url.pathExtension.lowercased() == "app" else { continue }
                let name = normalize(url.deletingPathExtension().lastPathComponent)
                if name == wanted { return url }
            }
        }
        return nil
    }
}
