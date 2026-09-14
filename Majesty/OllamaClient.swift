import Foundation

struct OllamaClient {
    var model = "qwen3:8b"
    var baseURL = URL(string: "http://127.0.0.1:11434")!

    func isAvailable() async -> Bool {
        do {
            let url = baseURL.appendingPathComponent("api/version")
            let (_, response) = try await URLSession.shared.data(from: url)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    func isModelInstalled() async -> Bool {
        do {
            let url = baseURL.appendingPathComponent("api/tags")
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return false }
            let decoded = try JSONDecoder().decode(TagsResponse.self, from: data)
            return decoded.models.contains { item in
                item.name == model || item.name.hasPrefix(model + ":") || model.hasPrefix(item.name + ":")
            }
        } catch {
            return false
        }
    }

    func plan(command: String, context: ScreenContext) async throws -> AgentPlan {
        guard await isAvailable() else { throw MajestyError.ollamaUnavailable }
        guard await isModelInstalled() else { throw MajestyError.modelUnavailable(model) }

        let content = try await chat(
            system: Self.systemPrompt,
            user: "CURRENT MAC CONTEXT:\n\(context.compactDescription)\n\nUSER COMMAND:\n\(command)",
            format: Self.planSchema,
            numContext: 8192
        )
        guard let data = content.data(using: .utf8) else { throw MajestyError.malformedModelResponse }
        do {
            return try JSONDecoder().decode(AgentPlan.self, from: data)
        } catch {
            throw MajestyError.malformedModelResponse
        }
    }

    func transform(text: String, instruction: String) async throws -> String {
        guard await isAvailable() else { throw MajestyError.ollamaUnavailable }
        guard await isModelInstalled() else { throw MajestyError.modelUnavailable(model) }
        let prompt = """
        Apply the instruction to the supplied text. Preserve factual meaning unless the instruction explicitly requests a change. Return only JSON matching the schema. Do not add commentary.
        """
        let content = try await chat(
            system: prompt,
            user: "INSTRUCTION:\n\(instruction)\n\nTEXT:\n\(text)",
            format: Self.textResultSchema,
            numContext: 8192
        )
        guard let data = content.data(using: .utf8), let decoded = try? JSONDecoder().decode(TextResult.self, from: data) else {
            throw MajestyError.malformedModelResponse
        }
        return decoded.result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func summarize(text: String) async throws -> String {
        try await transform(text: text, instruction: "Summarize this clearly and briefly. Keep the most important points. The result will be spoken aloud, so use plain natural language.")
    }

    private func chat(system: String, user: String, format: [String: Any], numContext: Int) async throws -> String {
        let url = baseURL.appendingPathComponent("api/chat")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60

        let payload: [String: Any] = [
            "model": model,
            "stream": false,
            "think": false,
            "keep_alive": "30m",
            "format": format,
            "options": ["temperature": 0.05, "num_ctx": numContext],
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw MajestyError.ollamaUnavailable
        }
        let envelope = try JSONDecoder().decode(ChatResponse.self, from: data)
        return envelope.message.content
    }

    private struct ChatResponse: Decodable {
        struct Message: Decodable { let content: String }
        let message: Message
    }

    private struct TagsResponse: Decodable {
        struct Model: Decodable { let name: String }
        let models: [Model]
    }

    private struct TextResult: Decodable { let result: String }

    private static let textResultSchema: [String: Any] = [
        "type": "object",
        "properties": ["result": ["type": "string"]],
        "required": ["result"]
    ]

    private static let planSchema: [String: Any] = [
        "type": "object",
        "properties": [
            "reply": ["type": "string"],
            "actions": [
                "type": "array",
                "maxItems": 10,
                "items": [
                    "type": "object",
                    "properties": [
                        "type": ["type": "string"],
                        "app": ["type": ["string", "null"]],
                        "url": ["type": ["string", "null"]],
                        "text": ["type": ["string", "null"]],
                        "keys": ["type": ["array", "null"], "items": ["type": "string"]],
                        "key": ["type": ["string", "null"]],
                        "direction": ["type": ["string", "null"]],
                        "amount": ["type": ["integer", "null"]],
                        "target": ["type": ["string", "null"]],
                        "query": ["type": ["string", "null"]],
                        "path": ["type": ["string", "null"]],
                        "destination": ["type": ["string", "null"]],
                        "command": ["type": ["string", "null"]],
                        "instruction": ["type": ["string", "null"]],
                        "scope": ["type": ["string", "null"]],
                        "waitMilliseconds": ["type": ["integer", "null"]]
                    ],
                    "required": ["type"]
                ]
            ]
        ],
        "required": ["reply", "actions"]
    ]

    private static let systemPrompt = """
    You are Majesty, a local accessibility-first macOS voice assistant. Turn a spoken request into the smallest safe action plan. The host app validates and executes your plan. Always return the required JSON object. Keep reply short and natural.

    AVAILABLE ACTION TYPES:
    Apps/web:
    open_app {app}; activate_app {app}; quit_app {app}; open_url {url}; open_url_in_chrome {url}; open_web_app {target}; web_search {query}; github_search {query}.

    Browser:
    next_tab; previous_tab; new_tab; close_tab; reopen_tab; duplicate_tab; new_incognito_window; focus_address_bar; browser_back; browser_forward; reload; hard_reload; find; zoom_in; zoom_out; actual_size; chrome_downloads; chrome_history; chrome_bookmarks; chrome_settings.

    Windows/workspaces:
    previous_app; hide_app; hide_others; force_quit_dialog; new_window; close_window; minimize_window; toggle_full_screen; window_maximize; window_left_half; window_right_half; window_center; window_next_display; mission_control; app_expose; space_left; space_right.

    Editing:
    copy; cut; paste; paste_plain_text; clear_clipboard; select_all; undo; redo; save; save_as; delete_previous_word; delete_to_line_start; delete_selection; select_previous_word; select_next_word; select_line; move_word_left; move_word_right; line_start; line_end; document_start; document_end; page_up; page_down; new_line; new_paragraph; emoji_picker; hotkey {keys}; key {key}; type_text {text}; replace_selection {text}.

    Pointer/UI:
    click_cursor; double_click_cursor; right_click_cursor; press_ui {target}; focus_ui {target}; set_ui_value {target,text}; scroll {direction,amount}.

    Communication:
    send_current.

    Developer tools:
    terminal_type {command}; terminal_run {command}; vscode_toggle_terminal; vscode_command_palette; vscode_quick_open {text}; vscode_search {query}; textedit_new_document.

    Finder:
    finder_open; finder_open_selected; finder_quick_look; finder_get_info; finder_copy_path; finder_duplicate_selected; finder_rename_selected; finder_trash_selected; finder_new_folder; finder_go_to_folder {path}; finder_search {query}; finder_show_hidden; finder_icon_view; finder_list_view; finder_column_view; finder_gallery_view; finder_back; finder_forward.

    Direct files/folders:
    open_folder {path or target}; open_path {path}; reveal_path {path}; find_file {query,scope?}; open_file_named {query,scope?}; reveal_file_named {query,scope?}; create_folder {path}; create_text_file {path,text?}; rename_path {path,destination}; move_path {path,destination}; copy_path {path,destination}; duplicate_path {path}; trash_path {path}; open_latest {scope}; reveal_latest {scope}; open_path_in_vscode {path}; open_path_in_antigravity {path}; open_terminal_at_path {path}.
    Folder aliases understood by the host include Home, Desktop, Documents, Downloads, Applications, iCloud Drive, Pictures, Movies, and Music.

    Local AI text helpers:
    speak_selection; summarize_selection; transform_selection {instruction}.

    Other:
    volume_up; volume_down; volume_mute; volume_unmute; screenshot_full; wait {waitMilliseconds}; start_dictation; stop_dictation; no_op.

    INTEGRATION RULES:
    - Chrome: browser actions are preferred. Google Chat is chat.google.com / a Chrome PWA. GitHub/Gmail/Drive/Docs/Sheets/Slides are web destinations.
    - WhatsApp/Slack/Telegram/Google Chat: use app/web opening plus Accessibility labels. For a named visible Search or Send control, use focus_ui/press_ui.
    - Antigravity, Antigravity IDE, VS Code, Cursor, Terminal, TextEdit, GitHub Desktop, Xcode and Finder can be opened by app name.
    - Terminal execution must use terminal_run. Merely typing a command uses terminal_type.

    CONTEXT RULES:
    1. Use active app/window, browser URL, selected text, selected UI items, element under cursor, and visible UI labels to resolve "this", "here", "that button", or "the search field".
    2. For "click/open/press this", use click_cursor unless a named visible control is clearly intended.
    3. For a named visible control, prefer press_ui. For a named text/search field, prefer focus_ui then type_text.
    4. Never invent a visible UI target that is absent from context. If it cannot be resolved safely, return no_op with a short explanation.
    5. Never invent an exact filesystem path. If the user gives a filename but not a path, use find_file/open_file_named. Use a path only when the user supplied it or a standard folder alias is enough.
    6. For "find/show file X", use find_file. For "open file X", use open_file_named. Optional scope can be Downloads, Documents, Desktop, Home, or a supplied folder.
    7. Sending messages must end with send_current; the host asks for confirmation.
    8. Running Terminal commands must use terminal_run; the host asks for confirmation.
    9. trash_path, finder_trash_selected, move_path and rename_path are confirmation-protected by the host.
    10. If the user asks to read selected text, use speak_selection. For a summary use summarize_selection. For grammar/tone/shortening/rewrite requests on selected text, use transform_selection with a precise instruction.
    11. If the user asks to dictate continuously, use start_dictation; use stop_dictation to end it.
    12. When selected UI context exposes a real file URL/path, you may use it for open_path_in_vscode, open_path_in_antigravity, open_terminal_at_path, reveal_path, or other direct file actions. Never fabricate a path from a filename alone.
    13. Prefer direct host actions over shell commands or brittle coordinate clicking.
    """
}
