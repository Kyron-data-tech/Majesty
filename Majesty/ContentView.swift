import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject var controller: AssistantController
    @State private var testCommand = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            header
            mainStatus
            checks

            if !controller.accessibilityAllowed { accessibilityWarning }
            if controller.ollamaAvailable && !controller.modelInstalled { modelWarning }

            quickActions
            Divider()
            commandTester

            HStack(alignment: .top, spacing: 14) {
                GroupBox("What Majesty sees") {
                    ScrollView {
                        Text(controller.contextSummary.isEmpty ? "Press Refresh to read the current Mac context." : controller.contextSummary)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(minHeight: 220)
                }
                .frame(maxWidth: .infinity)

                GroupBox("Recent activity") {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 7) {
                            if controller.history.isEmpty {
                                Text("Your voice commands will appear here.").foregroundStyle(.secondary)
                            }
                            ForEach(Array(controller.history.enumerated()), id: \.offset) { _, item in
                                Text(item).font(.caption)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(minHeight: 220)
                }
                .frame(maxWidth: .infinity)
            }

            footer
        }
        .padding(22)
        .frame(minWidth: 920, minHeight: 730)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "crown.fill").font(.system(size: 34))
            VStack(alignment: .leading, spacing: 2) {
                Text("Majesty").font(.largeTitle.bold())
                Text("Local, accessibility-first voice control for your Mac").foregroundStyle(.secondary)
            }
            Spacer()
            if controller.dictationMode {
                Label("DICTATING", systemImage: "mic.fill")
                    .font(.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.red.opacity(0.14), in: Capsule())
            }
            Circle().fill(controller.running ? Color.green : Color.gray).frame(width: 10, height: 10)
        }
    }

    private var mainStatus: some View {
        GroupBox {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(controller.status).font(.title3.bold())
                    if !controller.transcript.isEmpty {
                        Text(controller.transcript).foregroundStyle(.secondary).lineLimit(3)
                    } else if controller.dictationMode {
                        Text("Speak normally. Wake Majesty when you want a command.").foregroundStyle(.secondary)
                    } else {
                        Text("Say “Majesty”, then your command.").foregroundStyle(.secondary)
                    }
                    if controller.awaitingConfirmation {
                        Text("A protected action is waiting for CONFIRM or CANCEL.")
                            .font(.caption.bold()).foregroundStyle(.orange)
                    }
                }
                Spacer()
                if controller.running {
                    Button("Stop") { controller.stop() }
                } else {
                    Button("Start Majesty") { Task { await controller.start() } }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(4)
        }
    }

    private var checks: some View {
        HStack(spacing: 10) {
            StatusPill(title: "Accessibility", ok: controller.accessibilityAllowed)
            StatusPill(title: "Ollama", ok: controller.ollamaAvailable)
            StatusPill(title: "Qwen3 8B", ok: controller.modelInstalled)
            StatusPill(title: "On-device speech", ok: controller.onDeviceSpeech)
            Spacer()
            Button("Refresh") { Task { await controller.refreshChecks() } }
        }
    }

    private var quickActions: some View {
        GroupBox("Quick actions") {
            HStack(spacing: 8) {
                quickButton("Dictate", command: "start dictation", icon: "mic")
                quickButton("Downloads", command: "open downloads", icon: "arrow.down.circle")
                quickButton("Finder", command: "open finder", icon: "folder")
                quickButton("Chrome", command: "open chrome", icon: "globe")
                quickButton("VS Code", command: "open vscode", icon: "chevron.left.forwardslash.chevron.right")
                quickButton("Left", command: "move window left", icon: "rectangle.lefthalf.inset.filled")
                quickButton("Right", command: "move window right", icon: "rectangle.righthalf.inset.filled")
                quickButton("Screenshot", command: "take screenshot", icon: "camera")
                Spacer()
            }
            .padding(.vertical, 3)
        }
    }

    private func quickButton(_ title: String, command: String, icon: String) -> some View {
        Button {
            Task { await controller.testCommand(command) }
        } label: {
            Label(title, systemImage: icon)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private var accessibilityWarning: some View {
        HStack {
            Text("Majesty needs Accessibility permission to click, type, read UI controls, and control apps.")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Open Settings") { controller.openAccessibilitySettings() }
        }
    }

    private var modelWarning: some View {
        HStack {
            Text("Ollama is running, but qwen3:8b is not installed. In Terminal run: ollama pull qwen3:8b")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Ollama Website") { controller.openOllamaDownload() }
        }
    }

    private var commandTester: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Test a command without speaking").font(.headline)
            HStack {
                TextField("e.g. Find README, open latest download, or rewrite professionally", text: $testCommand)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { runTest() }
                Button("Run") { runTest() }
                    .disabled(testCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Useful commands").font(.headline)
            Text("“Majesty, open Downloads” • “find file README” • “open latest download” • “quick look this” • “move window left” • “start dictation” • “rewrite professionally” • “read this” • “open Google Chat” • “click this”")
                .font(.caption).foregroundStyle(.secondary)
            Text("Sending messages, Terminal execution, file moves/renames/trash, and quitting apps require confirmation.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func runTest() {
        let command = testCommand
        testCommand = ""
        Task { await controller.testCommand(command) }
    }
}

private struct StatusPill: View {
    let title: String
    let ok: Bool

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
            Text(title)
        }
        .font(.caption)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.quaternary, in: Capsule())
    }
}

struct MenuBarView: View {
    @EnvironmentObject var controller: AssistantController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(controller.dictationMode ? "Dictating" : controller.status,
                  systemImage: controller.dictationMode ? "mic.fill" : "crown.fill")
                .font(.headline)
            if controller.running {
                Button("Stop Majesty") { controller.stop() }
            } else {
                Button("Start Majesty") { Task { await controller.start() } }
            }
            Button("Start Dictation") { Task { await controller.testCommand("start dictation") } }
            Button("Open Downloads") { Task { await controller.testCommand("open downloads") } }
            Button("Refresh context") { Task { await controller.refreshChecks() } }
            Divider()
            Button("Quit Majesty") { NSApplication.shared.terminate(nil) }
        }
        .padding(10)
        .frame(width: 270)
    }
}
