import Foundation

enum SafetyPolicy {
    static func actionsRequiringConfirmation(_ actions: [AgentAction]) -> [AgentAction] {
        actions.filter { requiresConfirmation($0) }
    }

    static func requiresConfirmation(_ action: AgentAction) -> Bool {
        switch action.type.lowercased() {
        case "send_current", "terminal_run", "quit_app", "finder_trash_selected", "trash_path", "rename_path", "move_path":
            return true
        default:
            return false
        }
    }

    static func confirmationPrompt(for actions: [AgentAction]) -> String {
        if actions.contains(where: { $0.type.lowercased() == "send_current" }) {
            return "Ready to send. Wake me and say confirm, or say cancel."
        }
        if actions.contains(where: { $0.type.lowercased() == "terminal_run" }) {
            return "The Terminal command is ready. Wake me and say confirm to run it, or say cancel."
        }
        if actions.contains(where: { $0.type.lowercased() == "finder_trash_selected" || $0.type.lowercased() == "trash_path" }) {
            return "Ready to move the item to Trash. Wake me and say confirm, or say cancel."
        }
        if actions.contains(where: { $0.type.lowercased() == "move_path" || $0.type.lowercased() == "rename_path" }) {
            return "Ready to move or rename the file. Wake me and say confirm, or say cancel."
        }
        if actions.contains(where: { $0.type.lowercased() == "quit_app" }) {
            return "Ready to quit the app. Wake me and say confirm, or say cancel."
        }
        return "This action needs confirmation. Wake me and say confirm, or say cancel."
    }
}
