import Foundation

struct FastCommandRouter {
    private let catalog = AppCatalog.shared

    func plan(for command: String) -> AgentPlan? {
        let raw = command.trimmingCharacters(in: .whitespacesAndNewlines)
        let c = normalize(raw)

        let exact: [String: AgentPlan] = [
            // Browser
            "next tab": .init(reply: "Next tab.", actions: [.init(type: "next_tab")]),
            "switch tab": .init(reply: "Next tab.", actions: [.init(type: "next_tab")]),
            "previous tab": .init(reply: "Previous tab.", actions: [.init(type: "previous_tab")]),
            "last tab": .init(reply: "Previous tab.", actions: [.init(type: "previous_tab")]),
            "close tab": .init(reply: "Closing tab.", actions: [.init(type: "close_tab")]),
            "close this tab": .init(reply: "Closing tab.", actions: [.init(type: "close_tab")]),
            "new tab": .init(reply: "New tab.", actions: [.init(type: "new_tab")]),
            "reopen tab": .init(reply: "Reopening tab.", actions: [.init(type: "reopen_tab")]),
            "duplicate tab": .init(reply: "Duplicating tab.", actions: [.init(type: "duplicate_tab")]),
            "new incognito window": .init(reply: "Opening Incognito.", actions: [.init(type: "new_incognito_window")]),
            "focus address bar": .init(reply: "Address bar.", actions: [.init(type: "focus_address_bar")]),
            "address bar": .init(reply: "Address bar.", actions: [.init(type: "focus_address_bar")]),
            "go back": .init(reply: "Going back.", actions: [.init(type: "browser_back")]),
            "go forward": .init(reply: "Going forward.", actions: [.init(type: "browser_forward")]),
            "reload": .init(reply: "Reloading.", actions: [.init(type: "reload")]),
            "refresh page": .init(reply: "Reloading.", actions: [.init(type: "reload")]),
            "hard reload": .init(reply: "Reloading.", actions: [.init(type: "hard_reload")]),
            "open chrome downloads": .init(reply: "Opening downloads.", actions: [.init(type: "chrome_downloads")]),
            "open chrome history": .init(reply: "Opening history.", actions: [.init(type: "chrome_history")]),
            "open chrome bookmarks": .init(reply: "Opening bookmarks.", actions: [.init(type: "chrome_bookmarks")]),
            "open chrome settings": .init(reply: "Opening Chrome settings.", actions: [.init(type: "chrome_settings")]),

            // Editing / dictation
            "copy": .init(reply: "Copied.", actions: [.init(type: "copy")]),
            "copy this": .init(reply: "Copied.", actions: [.init(type: "copy")]),
            "cut": .init(reply: "Cut.", actions: [.init(type: "cut")]),
            "paste": .init(reply: "Pasting.", actions: [.init(type: "paste")]),
            "paste as plain text": .init(reply: "Pasting plain text.", actions: [.init(type: "paste_plain_text")]),
            "paste plain text": .init(reply: "Pasting plain text.", actions: [.init(type: "paste_plain_text")]),
            "clear clipboard": .init(reply: "Clipboard cleared.", actions: [.init(type: "clear_clipboard")]),
            "emoji picker": .init(reply: "Emoji picker.", actions: [.init(type: "emoji_picker")]),
            "open emoji picker": .init(reply: "Emoji picker.", actions: [.init(type: "emoji_picker")]),
            "select all": .init(reply: "Selected.", actions: [.init(type: "select_all")]),
            "undo": .init(reply: "Undone.", actions: [.init(type: "undo")]),
            "redo": .init(reply: "Redone.", actions: [.init(type: "redo")]),
            "save": .init(reply: "Saving.", actions: [.init(type: "save")]),
            "save as": .init(reply: "Save as.", actions: [.init(type: "save_as")]),
            "new line": .init(reply: "", actions: [.init(type: "new_line")]),
            "new paragraph": .init(reply: "", actions: [.init(type: "new_paragraph")]),
            "delete last word": .init(reply: "", actions: [.init(type: "delete_previous_word")]),
            "delete selection": .init(reply: "", actions: [.init(type: "delete_selection")]),
            "start dictation": .init(reply: "Dictation on.", actions: [.init(type: "start_dictation")]),
            "dictation on": .init(reply: "Dictation on.", actions: [.init(type: "start_dictation")]),
            "stop dictation": .init(reply: "Dictation off.", actions: [.init(type: "stop_dictation")]),
            "dictation off": .init(reply: "Dictation off.", actions: [.init(type: "stop_dictation")]),
            "read this": .init(reply: "", actions: [.init(type: "speak_selection")]),
            "read selected text": .init(reply: "", actions: [.init(type: "speak_selection")]),
            "summarize this": .init(reply: "", actions: [.init(type: "summarize_selection")]),
            "summarize selected text": .init(reply: "", actions: [.init(type: "summarize_selection")]),
            "fix grammar": .init(reply: "", actions: [.init(type: "transform_selection", instruction: "Fix grammar and spelling. Preserve the meaning and tone. Return only the rewritten text.")]),
            "rewrite professionally": .init(reply: "", actions: [.init(type: "transform_selection", instruction: "Rewrite this in a professional, clear tone. Return only the rewritten text.")]),
            "make this shorter": .init(reply: "", actions: [.init(type: "transform_selection", instruction: "Make this shorter and clearer without losing important meaning. Return only the rewritten text.")]),
            "make this friendlier": .init(reply: "", actions: [.init(type: "transform_selection", instruction: "Rewrite this in a friendly, natural tone. Return only the rewritten text.")]),

            // Pointer/UI
            "click this": .init(reply: "Clicking.", actions: [.init(type: "click_cursor")]),
            "open this": .init(reply: "Opening it.", actions: [.init(type: "click_cursor")]),
            "press this": .init(reply: "Pressing it.", actions: [.init(type: "click_cursor")]),
            "double click this": .init(reply: "Double clicking.", actions: [.init(type: "double_click_cursor")]),
            "right click this": .init(reply: "Opening the menu.", actions: [.init(type: "right_click_cursor")]),
            "scroll down": .init(reply: "Scrolling.", actions: [.init(type: "scroll", direction: "down", amount: 5)]),
            "scroll up": .init(reply: "Scrolling.", actions: [.init(type: "scroll", direction: "up", amount: 5)]),
            "page down": .init(reply: "", actions: [.init(type: "page_down")]),
            "page up": .init(reply: "", actions: [.init(type: "page_up")]),

            // Window/workspaces
            "maximize window": .init(reply: "Maximizing window.", actions: [.init(type: "window_maximize")]),
            "maximize this window": .init(reply: "Maximizing window.", actions: [.init(type: "window_maximize")]),
            "move window left": .init(reply: "Moving window left.", actions: [.init(type: "window_left_half")]),
            "left half": .init(reply: "Moving window left.", actions: [.init(type: "window_left_half")]),
            "move window right": .init(reply: "Moving window right.", actions: [.init(type: "window_right_half")]),
            "right half": .init(reply: "Moving window right.", actions: [.init(type: "window_right_half")]),
            "center window": .init(reply: "Centering window.", actions: [.init(type: "window_center")]),
            "move window to next screen": .init(reply: "Moving window.", actions: [.init(type: "window_next_display")]),
            "move window to next monitor": .init(reply: "Moving window.", actions: [.init(type: "window_next_display")]),
            "mission control": .init(reply: "", actions: [.init(type: "mission_control")]),
            "hide this app": .init(reply: "Hiding app.", actions: [.init(type: "hide_app")]),
            "hide other apps": .init(reply: "Hiding other apps.", actions: [.init(type: "hide_others")]),
            "force quit": .init(reply: "Opening Force Quit.", actions: [.init(type: "force_quit_dialog")]),
            "previous desktop": .init(reply: "", actions: [.init(type: "space_left")]),
            "next desktop": .init(reply: "", actions: [.init(type: "space_right")]),

            // Finder / files
            "open finder": .init(reply: "Opening Finder.", actions: [.init(type: "finder_open")]),
            "open desktop": .init(reply: "Opening Desktop.", actions: [.init(type: "open_folder", target: "Desktop")]),
            "open downloads": .init(reply: "Opening Downloads.", actions: [.init(type: "open_folder", target: "Downloads")]),
            "open documents": .init(reply: "Opening Documents.", actions: [.init(type: "open_folder", target: "Documents")]),
            "open home folder": .init(reply: "Opening Home.", actions: [.init(type: "open_folder", target: "Home")]),
            "open applications folder": .init(reply: "Opening Applications.", actions: [.init(type: "open_folder", target: "Applications")]),
            "open icloud drive": .init(reply: "Opening iCloud Drive.", actions: [.init(type: "open_folder", target: "iCloud Drive")]),
            "open latest download": .init(reply: "Opening your latest download.", actions: [.init(type: "open_latest", scope: "Downloads")]),
            "show latest download": .init(reply: "Showing your latest download.", actions: [.init(type: "reveal_latest", scope: "Downloads")]),
            "quick look": .init(reply: "", actions: [.init(type: "finder_quick_look")]),
            "quick look this": .init(reply: "", actions: [.init(type: "finder_quick_look")]),
            "open selected file": .init(reply: "Opening selected item.", actions: [.init(type: "finder_open_selected")]),
            "get info": .init(reply: "", actions: [.init(type: "finder_get_info")]),
            "copy file path": .init(reply: "Path copied.", actions: [.init(type: "finder_copy_path")]),
            "copy selected file path": .init(reply: "Path copied.", actions: [.init(type: "finder_copy_path")]),
            "duplicate selected file": .init(reply: "Duplicating.", actions: [.init(type: "finder_duplicate_selected")]),
            "rename selected file": .init(reply: "Ready to rename.", actions: [.init(type: "finder_rename_selected")]),
            "move selected file to trash": .init(reply: "Ready to trash it.", actions: [.init(type: "finder_trash_selected")]),
            "trash selected file": .init(reply: "Ready to trash it.", actions: [.init(type: "finder_trash_selected")]),
            "new folder": .init(reply: "New folder.", actions: [.init(type: "finder_new_folder")]),
            "show hidden files": .init(reply: "Toggling hidden files.", actions: [.init(type: "finder_show_hidden")]),
            "list view": .init(reply: "List view.", actions: [.init(type: "finder_list_view")]),
            "icon view": .init(reply: "Icon view.", actions: [.init(type: "finder_icon_view")]),
            "column view": .init(reply: "Column view.", actions: [.init(type: "finder_column_view")]),
            "gallery view": .init(reply: "Gallery view.", actions: [.init(type: "finder_gallery_view")]),

            // App shortcuts
            "send this": .init(reply: "Ready to send.", actions: [.init(type: "send_current")]),
            "send it": .init(reply: "Ready to send.", actions: [.init(type: "send_current")]),
            "send message": .init(reply: "Ready to send.", actions: [.init(type: "send_current")]),
            "open google chat": .init(reply: "Opening Google Chat.", actions: [.init(type: "open_web_app", target: "Google Chat")]),
            "open github": .init(reply: "Opening GitHub.", actions: [.init(type: "open_web_app", target: "GitHub")]),
            "open whatsapp web": .init(reply: "Opening WhatsApp Web.", actions: [.init(type: "open_web_app", target: "WhatsApp Web")]),
            "open vscode terminal": .init(reply: "Opening the VS Code terminal.", actions: [.init(type: "vscode_toggle_terminal")]),
            "open command palette": .init(reply: "Command palette.", actions: [.init(type: "vscode_command_palette")]),
            "new textedit document": .init(reply: "New TextEdit document.", actions: [.init(type: "textedit_new_document")]),
            "take screenshot": .init(reply: "Screenshot saved to Desktop.", actions: [.init(type: "screenshot_full")]),
            "screenshot": .init(reply: "Screenshot saved to Desktop.", actions: [.init(type: "screenshot_full")]),
            "volume up": .init(reply: "", actions: [.init(type: "volume_up")]),
            "turn volume up": .init(reply: "", actions: [.init(type: "volume_up")]),
            "volume down": .init(reply: "", actions: [.init(type: "volume_down")]),
            "turn volume down": .init(reply: "", actions: [.init(type: "volume_down")]),
            "mute": .init(reply: "", actions: [.init(type: "volume_mute")]),
            "mute volume": .init(reply: "", actions: [.init(type: "volume_mute")]),
            "unmute": .init(reply: "", actions: [.init(type: "volume_unmute")])
        ]
        if let plan = exact[c] { return plan }

        if let query = value(afterAny: ["find file ", "find a file named ", "show me file ", "locate file "], in: raw), !query.isEmpty {
            return .init(reply: "Finding it.", actions: [.init(type: "find_file", query: query)])
        }
        if let query = value(afterAny: ["open file ", "open the file "], in: raw), !query.isEmpty {
            return .init(reply: "Opening it.", actions: [.init(type: "open_file_named", query: query)])
        }
        if let query = value(afterAny: ["search finder for ", "find in finder "], in: raw), !query.isEmpty {
            return .init(reply: "Searching Finder.", actions: [.init(type: "finder_search", query: query)])
        }
        if let path = value(afterAny: ["go to folder ", "open folder "], in: raw), !path.isEmpty {
            return .init(reply: "Opening folder.", actions: [.init(type: "open_folder", path: path)])
        }

        if let query = value(afterAny: ["search github for ", "github search for "], in: raw), !query.isEmpty {
            return .init(reply: "Searching GitHub.", actions: [.init(type: "github_search", query: query)])
        }
        if let query = value(afterAny: ["search google for ", "google ", "search the web for ", "search for "], in: raw), !query.isEmpty {
            return .init(reply: "Searching.", actions: [.init(type: "web_search", query: query)])
        }
        if let query = value(afterAny: ["search vscode for ", "search code for "], in: raw), !query.isEmpty {
            return .init(reply: "Searching in VS Code.", actions: [.init(type: "vscode_search", query: query)])
        }
        if let text = value(afterAny: ["type ", "write "], in: raw), !text.isEmpty {
            return .init(reply: "", actions: [.init(type: "type_text", text: text)])
        }
        if let target = value(afterAny: ["click ", "press "], in: raw), !target.isEmpty, !["this", "it"].contains(normalize(target)) {
            return .init(reply: "", actions: [.init(type: "press_ui", target: target)])
        }

        if let rest = value(afterAny: ["open ", "switch to ", "go to "], in: c), !rest.isEmpty {
            if let destination = catalog.webDestination(for: rest) {
                return .init(reply: "Opening \(destination.name).", actions: [.init(type: "open_web_app", target: destination.name)])
            }
            if let app = catalog.definition(for: rest) {
                return .init(reply: "Opening \(app.canonicalName).", actions: [.init(type: "open_app", app: app.canonicalName)])
            }
        }

        return nil
    }

    private func normalize(_ value: String) -> String {
        value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private func value(afterAny prefixes: [String], in source: String) -> String? {
        let lower = source.lowercased()
        for prefix in prefixes {
            if lower.hasPrefix(prefix) {
                let index = source.index(source.startIndex, offsetBy: min(prefix.count, source.count))
                return String(source[index...]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            }
        }
        return nil
    }
}
