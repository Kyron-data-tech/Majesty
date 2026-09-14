import AppKit
import ApplicationServices
import Foundation

@MainActor
final class ActionExecutor {
    private let accessibility: AccessibilityService
    private let apps: AppCatalog
    private let files = FileService()

    init(accessibility: AccessibilityService, apps: AppCatalog = .shared) {
        self.accessibility = accessibility
        self.apps = apps
    }

    func execute(_ action: AgentAction) async throws {
        switch action.type.lowercased() {
        case "open_app", "activate_app":
            guard let app = action.app else { return }
            try apps.openOrActivate(app)
        case "quit_app":
            guard let app = action.app else { return }
            try apps.quit(app)

        case "open_url":
            guard let raw = action.url else { return }
            openURL(raw)
        case "open_url_in_chrome":
            guard let raw = action.url, let url = normalizedURL(raw) else { return }
            try apps.openURL(url, in: "Google Chrome")
        case "open_web_app":
            guard let target = action.target ?? action.app else { return }
            if let destination = apps.webDestination(for: target) { openURL(destination.url) }
            else if let url = action.url { openURL(url) }
        case "web_search":
            guard let query = action.query ?? action.text else { return }
            openURL("https://www.google.com/search?q=\(query.urlQueryEncoded)")
        case "github_search":
            guard let query = action.query ?? action.text else { return }
            openURL("https://github.com/search?q=\(query.urlQueryEncoded)")

        // Browser
        case "next_tab": hotkey(["ctrl", "tab"])
        case "previous_tab": hotkey(["ctrl", "shift", "tab"])
        case "new_tab": hotkey(["cmd", "t"])
        case "close_tab": hotkey(["cmd", "w"])
        case "reopen_tab": hotkey(["cmd", "shift", "t"])
        case "new_incognito_window": hotkey(["cmd", "shift", "n"])
        case "focus_address_bar": hotkey(["cmd", "l"])
        case "browser_back": hotkey(["cmd", "["])
        case "browser_forward": hotkey(["cmd", "]"])
        case "reload": hotkey(["cmd", "r"])
        case "hard_reload": hotkey(["cmd", "shift", "r"])
        case "find": hotkey(["cmd", "f"])
        case "zoom_in": hotkey(["cmd", "+"])
        case "zoom_out": hotkey(["cmd", "-"])
        case "actual_size": hotkey(["cmd", "0"])
        case "chrome_downloads": try openChromeInternal("chrome://downloads")
        case "chrome_history": try openChromeInternal("chrome://history")
        case "chrome_bookmarks": try openChromeInternal("chrome://bookmarks")
        case "chrome_settings": try openChromeInternal("chrome://settings")
        case "duplicate_tab":
            hotkey(["cmd", "l"]); hotkey(["cmd", "c"]); hotkey(["cmd", "t"]); hotkey(["cmd", "v"]); pressKey("return")

        // App/window/workspace
        case "previous_app": hotkey(["cmd", "tab"])
        case "hide_app": hotkey(["cmd", "h"])
        case "hide_others": hotkey(["cmd", "option", "h"])
        case "force_quit_dialog": hotkey(["cmd", "option", "escape"])
        case "new_window": hotkey(["cmd", "n"])
        case "close_window": hotkey(["cmd", "w"])
        case "minimize_window": hotkey(["cmd", "m"])
        case "toggle_full_screen": hotkey(["ctrl", "cmd", "f"])
        case "window_maximize": _ = accessibility.maximizeFocusedWindow()
        case "window_left_half": _ = accessibility.tileFocusedWindowLeft()
        case "window_right_half": _ = accessibility.tileFocusedWindowRight()
        case "window_center": _ = accessibility.centerFocusedWindow()
        case "window_next_display": _ = accessibility.moveFocusedWindowToNextDisplay()
        case "mission_control": hotkey(["ctrl", "up"])
        case "app_expose": hotkey(["ctrl", "down"])
        case "space_left": hotkey(["ctrl", "left"])
        case "space_right": hotkey(["ctrl", "right"])

        // Editing
        case "copy": hotkey(["cmd", "c"])
        case "cut": hotkey(["cmd", "x"])
        case "paste": hotkey(["cmd", "v"])
        case "paste_plain_text":
            if let text = NSPasteboard.general.string(forType: .string) { typeText(text) }
        case "clear_clipboard":
            NSPasteboard.general.clearContents()
        case "select_all": hotkey(["cmd", "a"])
        case "undo": hotkey(["cmd", "z"])
        case "redo": hotkey(["cmd", "shift", "z"])
        case "save": hotkey(["cmd", "s"])
        case "save_as": hotkey(["cmd", "shift", "s"])
        case "delete_previous_word": hotkey(["option", "backspace"])
        case "delete_to_line_start": hotkey(["cmd", "shift", "left"]); pressKey("backspace")
        case "delete_selection": pressKey("backspace")
        case "select_previous_word": hotkey(["option", "shift", "left"])
        case "select_next_word": hotkey(["option", "shift", "right"])
        case "select_line": hotkey(["cmd", "shift", "left"])
        case "move_word_left": hotkey(["option", "left"])
        case "move_word_right": hotkey(["option", "right"])
        case "line_start": hotkey(["cmd", "left"])
        case "line_end": hotkey(["cmd", "right"])
        case "document_start": hotkey(["cmd", "up"])
        case "document_end": hotkey(["cmd", "down"])
        case "page_up": pressKey("pageup")
        case "page_down": pressKey("pagedown")
        case "new_line": pressKey("return")
        case "new_paragraph": pressKey("return"); pressKey("return")
        case "emoji_picker": hotkey(["ctrl", "cmd", "space"])
        case "hotkey": hotkey(action.keys ?? [])
        case "key": if let key = action.key { pressKey(key) }
        case "type_text": if let text = action.text { typeText(text) }
        case "replace_selection": if let text = action.text { typeText(text) }

        // Pointer/UI
        case "click_cursor": clickCursor()
        case "double_click_cursor": doubleClickCursor()
        case "right_click_cursor": rightClickCursor()
        case "press_ui":
            guard let target = action.target, accessibility.pressVisibleElement(named: target) else {
                throw MajestyError.uiElementNotFound(action.target ?? "element")
            }
        case "focus_ui":
            guard let target = action.target, accessibility.focusVisibleElement(named: target) else {
                throw MajestyError.uiElementNotFound(action.target ?? "element")
            }
        case "set_ui_value":
            guard let target = action.target, let text = action.text, accessibility.setValueOfVisibleElement(named: target, value: text) else {
                throw MajestyError.uiElementNotFound(action.target ?? "element")
            }
        case "scroll": scroll(action.direction ?? "down", amount: action.amount ?? 3)

        // Communication
        case "send_current": pressKey("return")

        // Terminal / editors
        case "terminal_type":
            try apps.openOrActivate("Terminal")
            try await wait(milliseconds: 350)
            if let command = action.command ?? action.text { typeText(command) }
        case "terminal_run":
            try apps.openOrActivate("Terminal")
            try await wait(milliseconds: 350)
            if let command = action.command ?? action.text, !command.isEmpty { typeText(command) }
            pressKey("return")
        case "vscode_toggle_terminal":
            try apps.openOrActivate("Visual Studio Code")
            try await wait(milliseconds: 250)
            hotkey(["ctrl", "`"])
        case "vscode_command_palette":
            try apps.openOrActivate("Visual Studio Code")
            try await wait(milliseconds: 250)
            hotkey(["cmd", "shift", "p"])
        case "vscode_quick_open":
            try apps.openOrActivate("Visual Studio Code")
            try await wait(milliseconds: 250)
            hotkey(["cmd", "p"])
            if let text = action.text ?? action.query { typeText(text) }
        case "vscode_search":
            try apps.openOrActivate("Visual Studio Code")
            try await wait(milliseconds: 250)
            hotkey(["cmd", "shift", "f"])
            if let text = action.text ?? action.query { typeText(text) }
        case "textedit_new_document":
            try apps.openOrActivate("TextEdit")
            try await wait(milliseconds: 250)
            hotkey(["cmd", "n"])

        // Finder keyboard workflows
        case "finder_open": try await finder { }
        case "finder_open_selected": try await finder { hotkey(["cmd", "o"]) }
        case "finder_quick_look": try await finder { pressKey("space") }
        case "finder_get_info": try await finder { hotkey(["cmd", "i"]) }
        case "finder_copy_path": try await finder { hotkey(["cmd", "option", "c"]) }
        case "finder_duplicate_selected": try await finder { hotkey(["cmd", "d"]) }
        case "finder_rename_selected": try await finder { pressKey("return") }
        case "finder_trash_selected": try await finder { hotkey(["cmd", "backspace"]) }
        case "finder_new_folder": try await finder { hotkey(["cmd", "shift", "n"]) }
        case "finder_go_to_folder":
            try await finder {
                hotkey(["cmd", "shift", "g"])
                if let path = action.path ?? action.text { typeText(NSString(string: path).expandingTildeInPath); pressKey("return") }
            }
        case "finder_search":
            try await finder {
                hotkey(["cmd", "f"])
                if let query = action.query ?? action.text { typeText(query) }
            }
        case "finder_show_hidden": try await finder { hotkey(["cmd", "shift", "."]) }
        case "finder_icon_view": try await finder { hotkey(["cmd", "1"]) }
        case "finder_list_view": try await finder { hotkey(["cmd", "2"]) }
        case "finder_column_view": try await finder { hotkey(["cmd", "3"]) }
        case "finder_gallery_view": try await finder { hotkey(["cmd", "4"]) }
        case "finder_back": try await finder { hotkey(["cmd", "["]) }
        case "finder_forward": try await finder { hotkey(["cmd", "]"]) }

        // Direct file/folder actions
        case "open_folder":
            guard let target = action.path ?? action.target ?? action.text else { return }
            try files.openFolder(named: target)
        case "open_path":
            guard let path = action.path ?? action.text else { return }
            let url = files.url(for: path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw MajestyError.fileNotFound(path) }
            NSWorkspace.shared.open(url)
        case "reveal_path":
            guard let path = action.path ?? action.text else { return }
            let url = files.url(for: path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw MajestyError.fileNotFound(path) }
            NSWorkspace.shared.activateFileViewerSelecting([url])
        case "find_file", "reveal_file_named":
            guard let query = action.query ?? action.text ?? action.target else { return }
            let found = try await files.findFirst(named: query, in: action.scope ?? action.path)
            NSWorkspace.shared.activateFileViewerSelecting([found])
        case "open_file_named":
            guard let query = action.query ?? action.text ?? action.target else { return }
            let found = try await files.findFirst(named: query, in: action.scope ?? action.path)
            NSWorkspace.shared.open(found)
        case "create_folder":
            guard let path = action.path ?? action.target ?? action.text else { return }
            try files.createFolder(at: path)
        case "create_text_file":
            guard let path = action.path ?? action.target else { return }
            try files.createTextFile(at: path, text: action.text)
        case "rename_path":
            guard let path = action.path, let destination = action.destination ?? action.target else { return }
            try files.renameItem(at: path, to: destination)
        case "move_path":
            guard let path = action.path, let destination = action.destination ?? action.target else { return }
            try files.moveItem(at: path, to: destination)
        case "copy_path":
            guard let path = action.path, let destination = action.destination ?? action.target else { return }
            try files.copyItem(at: path, to: destination)
        case "duplicate_path":
            guard let path = action.path ?? action.text else { return }
            try files.duplicateItem(at: path)
        case "trash_path":
            guard let path = action.path ?? action.text else { return }
            try files.trashItem(at: path)
        case "open_latest":
            try files.openLatest(in: action.scope ?? action.target ?? action.path ?? "Downloads")
        case "reveal_latest":
            try files.revealLatest(in: action.scope ?? action.target ?? action.path ?? "Downloads")
        case "open_path_in_vscode":
            guard let path = action.path ?? action.text else { return }
            let target = files.url(for: path)
            guard FileManager.default.fileExists(atPath: target.path) else { throw MajestyError.fileNotFound(path) }
            try apps.openURL(target, in: "Visual Studio Code")
        case "open_path_in_antigravity":
            guard let path = action.path ?? action.text else { return }
            let target = files.url(for: path)
            guard FileManager.default.fileExists(atPath: target.path) else { throw MajestyError.fileNotFound(path) }
            try apps.openURL(target, in: "Antigravity")
        case "open_terminal_at_path":
            guard let path = action.path ?? action.text else { return }
            let target = files.url(for: path)
            guard FileManager.default.fileExists(atPath: target.path) else { throw MajestyError.fileNotFound(path) }
            try apps.openURL(target, in: "Terminal")

        // System conveniences
        case "volume_up": try runAppleScript("set volume output volume ((output volume of (get volume settings)) + 10)")
        case "volume_down": try runAppleScript("set volume output volume ((output volume of (get volume settings)) - 10)")
        case "volume_mute": try runAppleScript("set volume with output muted")
        case "volume_unmute": try runAppleScript("set volume without output muted")

        // Capture
        case "screenshot_full":
            try captureFullScreenshot()

        case "wait":
            try await wait(milliseconds: action.waitMilliseconds ?? action.amount ?? 500)
        case "no_op", "start_dictation", "stop_dictation", "speak_selection", "summarize_selection", "transform_selection":
            break
        default:
            throw MajestyError.unsupportedAction(action.type)
        }
    }

    func typeText(_ text: String) {
        let units = Array(text.utf16)
        let chunkSize = 60
        var index = 0
        while index < units.count {
            let end = min(index + chunkSize, units.count)
            var chunk = Array(units[index..<end])
            let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)
            chunk.withUnsafeMutableBufferPointer { buffer in
                if let base = buffer.baseAddress {
                    down?.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: base)
                }
            }
            down?.post(tap: .cghidEventTap)
            let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false)
            up?.post(tap: .cghidEventTap)
            index = end
        }
    }

    private func normalizedURL(_ raw: String) -> URL? {
        let normalized = raw.contains("://") || raw.hasPrefix("chrome://") ? raw : "https://\(raw)"
        return URL(string: normalized)
    }

    private func openURL(_ raw: String) {
        if let url = normalizedURL(raw) { NSWorkspace.shared.open(url) }
    }

    private func openChromeInternal(_ raw: String) throws {
        guard let url = URL(string: raw) else { return }
        try apps.openURL(url, in: "Google Chrome")
    }

    private func finder(_ work: () -> Void) async throws {
        try apps.openOrActivate("Finder")
        try await wait(milliseconds: 250)
        work()
    }

    private func clickCursor() {
        if accessibility.pressElementUnderCursor() { return }
        mouseClick(typeDown: .leftMouseDown, typeUp: .leftMouseUp, button: .left)
    }

    private func doubleClickCursor() {
        let point = CGEvent(source: nil)?.location ?? .zero
        let down1 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        down1?.setIntegerValueField(.mouseEventClickState, value: 1)
        let up1 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
        up1?.setIntegerValueField(.mouseEventClickState, value: 1)
        let down2 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        down2?.setIntegerValueField(.mouseEventClickState, value: 2)
        let up2 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
        up2?.setIntegerValueField(.mouseEventClickState, value: 2)
        [down1, up1, down2, up2].forEach { $0?.post(tap: .cghidEventTap) }
    }

    private func rightClickCursor() {
        mouseClick(typeDown: .rightMouseDown, typeUp: .rightMouseUp, button: .right)
    }

    private func mouseClick(typeDown: CGEventType, typeUp: CGEventType, button: CGMouseButton) {
        let point = CGEvent(source: nil)?.location ?? .zero
        CGEvent(mouseEventSource: nil, mouseType: typeDown, mouseCursorPosition: point, mouseButton: button)?.post(tap: .cghidEventTap)
        CGEvent(mouseEventSource: nil, mouseType: typeUp, mouseCursorPosition: point, mouseButton: button)?.post(tap: .cghidEventTap)
    }

    private func hotkey(_ rawKeys: [String]) {
        guard !rawKeys.isEmpty else { return }
        let keys = rawKeys.map { $0.lowercased() }
        var flags: CGEventFlags = []
        if keys.contains("cmd") || keys.contains("command") { flags.insert(.maskCommand) }
        if keys.contains("shift") { flags.insert(.maskShift) }
        if keys.contains("ctrl") || keys.contains("control") { flags.insert(.maskControl) }
        if keys.contains("option") || keys.contains("alt") { flags.insert(.maskAlternate) }

        let modifierNames = Set(["cmd", "command", "shift", "ctrl", "control", "option", "alt"])
        guard let main = keys.last(where: { !modifierNames.contains($0) }), let code = keyCode(for: main) else { return }
        postKey(code, flags: flags)
    }

    private func pressKey(_ name: String) {
        guard let code = keyCode(for: name.lowercased()) else { return }
        postKey(code, flags: [])
    }

    private func scroll(_ direction: String, amount: Int) {
        let n = Int32(max(1, min(amount, 30)))
        let v: Int32
        let h: Int32
        switch direction.lowercased() {
        case "up": v = n; h = 0
        case "left": v = 0; h = n
        case "right": v = 0; h = -n
        default: v = -n; h = 0
        }
        CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: v, wheel2: h, wheel3: 0)?.post(tap: .cghidEventTap)
    }

    private func postKey(_ code: CGKeyCode, flags: CGEventFlags) {
        let down = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true)
        down?.flags = flags
        let up = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: false)
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private func keyCode(for key: String) -> CGKeyCode? {
        let map: [String: CGKeyCode] = [
            "a":0, "s":1, "d":2, "f":3, "h":4, "g":5, "z":6, "x":7, "c":8, "v":9,
            "b":11, "q":12, "w":13, "e":14, "r":15, "y":16, "t":17, "1":18, "2":19,
            "3":20, "4":21, "6":22, "5":23, "=":24, "+":24, "9":25, "7":26, "-":27, "8":28, "0":29,
            "]":30, "o":31, "u":32, "[":33, "i":34, "p":35, "return":36, "enter":36, "l":37,
            "j":38, "'":39, "k":40, ";":41, "\\":42, ",":43, "/":44, "n":45, "m":46, ".":47,
            "tab":48, "space":49, "`":50, "backspace":51, "delete":51, "escape":53, "esc":53,
            "home":115, "pageup":116, "end":119, "pagedown":121,
            "left":123, "right":124, "down":125, "up":126
        ]
        return map[key]
    }

    private func runAppleScript(_ source: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", source]
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 { throw MajestyError.fileOperationFailed("system command failed") }
        } catch let error as MajestyError {
            throw error
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    private func captureFullScreenshot() throws {
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first ?? FileManager.default.homeDirectoryForCurrentUser
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let output = desktop.appendingPathComponent("Majesty Screenshot \(formatter.string(from: Date())).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", output.path]
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus != 0 { throw MajestyError.fileOperationFailed("screencapture failed") }
        } catch let error as MajestyError {
            throw error
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    private func wait(milliseconds: Int) async throws {
        let bounded = max(0, min(milliseconds, 10_000))
        try await Task.sleep(nanoseconds: UInt64(bounded) * 1_000_000)
    }
}

private extension String {
    var urlQueryEncoded: String {
        addingPercentEncoding(withAllowedCharacters: {
            var allowed = CharacterSet.alphanumerics
            allowed.insert(charactersIn: "-._~")
            return allowed
        }()) ?? self
    }
}
