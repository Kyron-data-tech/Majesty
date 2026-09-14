import Foundation

struct UIElementSummary: Codable, Hashable {
    var role: String
    var title: String?
    var value: String?
    var description: String?

    var compact: String {
        var parts = [role]
        if let title, !title.isEmpty { parts.append("title=\(title)") }
        if let description, !description.isEmpty { parts.append("description=\(description)") }
        if let value, !value.isEmpty, value != title { parts.append("value=\(value.prefix(120))") }
        return parts.joined(separator: " | ")
    }
}

struct ScreenContext: Codable {
    var activeApp: String
    var bundleIdentifier: String?
    var windowTitle: String?
    var browserURL: String?
    var focusedRole: String?
    var focusedTitle: String?
    var focusedValue: String?
    var selectedText: String?
    var clipboardText: String?
    var cursorX: Double
    var cursorY: Double
    var cursorElementRole: String?
    var cursorElementTitle: String?
    var cursorElementValue: String?
    var selectedUIElements: [UIElementSummary]
    var visibleElements: [UIElementSummary]

    var compactDescription: String {
        var lines = ["Active app: \(activeApp)"]
        if let bundleIdentifier, !bundleIdentifier.isEmpty { lines.append("Bundle: \(bundleIdentifier)") }
        if let windowTitle, !windowTitle.isEmpty { lines.append("Window: \(windowTitle)") }
        if let browserURL, !browserURL.isEmpty { lines.append("Browser URL: \(browserURL)") }
        if let focusedRole { lines.append("Focused role: \(focusedRole)") }
        if let focusedTitle, !focusedTitle.isEmpty { lines.append("Focused title: \(focusedTitle)") }
        if let focusedValue, !focusedValue.isEmpty { lines.append("Focused value: \(focusedValue.prefix(300))") }
        if let selectedText, !selectedText.isEmpty { lines.append("Selected text: \(selectedText.prefix(1600))") }
        if let clipboardText, !clipboardText.isEmpty { lines.append("Clipboard: \(clipboardText.prefix(500))") }
        lines.append("Cursor: (\(Int(cursorX)), \(Int(cursorY)))")
        if let cursorElementRole { lines.append("Under cursor role: \(cursorElementRole)") }
        if let cursorElementTitle, !cursorElementTitle.isEmpty { lines.append("Under cursor title: \(cursorElementTitle)") }
        if let cursorElementValue, !cursorElementValue.isEmpty { lines.append("Under cursor value: \(cursorElementValue.prefix(300))") }
        if !selectedUIElements.isEmpty {
            lines.append("Selected UI items:")
            for element in selectedUIElements.prefix(12) { lines.append("- \(element.compact)") }
        }
        if !visibleElements.isEmpty {
            lines.append("Visible/actionable UI:")
            for element in visibleElements.prefix(55) { lines.append("- \(element.compact)") }
        }
        return lines.joined(separator: "\n")
    }
}

struct AgentPlan: Codable {
    var reply: String
    var actions: [AgentAction]
}

struct AgentAction: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var type: String
    var app: String?
    var url: String?
    var text: String?
    var keys: [String]?
    var key: String?
    var direction: String?
    var amount: Int?
    var target: String?
    var query: String?
    var path: String?
    var destination: String?
    var command: String?
    var instruction: String?
    var scope: String?
    var waitMilliseconds: Int?

    enum CodingKeys: String, CodingKey {
        case type, app, url, text, keys, key, direction, amount, target, query, path, destination, command, instruction, scope, waitMilliseconds
    }

    init(
        type: String,
        app: String? = nil,
        url: String? = nil,
        text: String? = nil,
        keys: [String]? = nil,
        key: String? = nil,
        direction: String? = nil,
        amount: Int? = nil,
        target: String? = nil,
        query: String? = nil,
        path: String? = nil,
        destination: String? = nil,
        command: String? = nil,
        instruction: String? = nil,
        scope: String? = nil,
        waitMilliseconds: Int? = nil
    ) {
        self.type = type
        self.app = app
        self.url = url
        self.text = text
        self.keys = keys
        self.key = key
        self.direction = direction
        self.amount = amount
        self.target = target
        self.query = query
        self.path = path
        self.destination = destination
        self.command = command
        self.instruction = instruction
        self.scope = scope
        self.waitMilliseconds = waitMilliseconds
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = UUID()
        type = try container.decode(String.self, forKey: .type)
        app = try container.decodeIfPresent(String.self, forKey: .app)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        text = try container.decodeIfPresent(String.self, forKey: .text)
        keys = try container.decodeIfPresent([String].self, forKey: .keys)
        key = try container.decodeIfPresent(String.self, forKey: .key)
        direction = try container.decodeIfPresent(String.self, forKey: .direction)
        amount = try container.decodeIfPresent(Int.self, forKey: .amount)
        target = try container.decodeIfPresent(String.self, forKey: .target)
        query = try container.decodeIfPresent(String.self, forKey: .query)
        path = try container.decodeIfPresent(String.self, forKey: .path)
        destination = try container.decodeIfPresent(String.self, forKey: .destination)
        command = try container.decodeIfPresent(String.self, forKey: .command)
        instruction = try container.decodeIfPresent(String.self, forKey: .instruction)
        scope = try container.decodeIfPresent(String.self, forKey: .scope)
        waitMilliseconds = try container.decodeIfPresent(Int.self, forKey: .waitMilliseconds)
    }
}

enum MajestyError: LocalizedError {
    case unsupportedAction(String)
    case appNotFound(String)
    case uiElementNotFound(String)
    case malformedModelResponse
    case ollamaUnavailable
    case modelUnavailable(String)
    case fileNotFound(String)
    case fileAlreadyExists(String)
    case fileOperationFailed(String)
    case noSelectedText

    var errorDescription: String? {
        switch self {
        case .unsupportedAction(let type): return "Majesty does not support the action ‘\(type)’ yet."
        case .appNotFound(let app): return "I could not find \(app) on this Mac."
        case .uiElementNotFound(let target): return "I could not find ‘\(target)’ in the visible interface."
        case .malformedModelResponse: return "The local model returned an invalid action plan."
        case .ollamaUnavailable: return "Ollama is not running."
        case .modelUnavailable(let model): return "The Ollama model \(model) is not installed."
        case .fileNotFound(let item): return "I could not find \(item)."
        case .fileAlreadyExists(let item): return "A file or folder already exists at \(item)."
        case .fileOperationFailed(let reason): return "The file operation failed: \(reason)"
        case .noSelectedText: return "Select some text first, then ask me again."
        }
    }
}
