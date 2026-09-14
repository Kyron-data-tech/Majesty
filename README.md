# Majesty v0.3

Majesty is a local-first macOS voice assistant built to reduce keyboard and mouse use. It listens for **“Majesty”**, uses macOS Accessibility for screen/UI context, uses **Qwen3 8B locally through Ollama** for natural-language planning, and executes a restricted set of native Mac actions.

## What changed in v0.3

- Major Finder/file layer: standard folders, fuzzy file search, open/reveal, latest download, create folder/text file, copy, duplicate, move, rename, Trash, Finder views, Quick Look, Get Info, hidden files, and Finder search.
- File move, rename and Trash are confirmation-protected; direct operations refuse to overwrite existing paths.
- Better context: browser URL detection and selected UI items are included when Accessibility exposes them.
- Window control: maximize, left/right half, center, next display, Mission Control and Spaces navigation.
- Chrome power actions: duplicate tab, Incognito, downloads, history, bookmarks, settings, hard reload.
- Selected-text AI helpers using local Qwen3 8B: read aloud, summarize, grammar fix, professional rewrite, shorten, friendly rewrite.
- Better dictation punctuation: comma, period/full stop, question mark, exclamation mark, colon, semicolon, dash, quotes, parentheses, new line and new paragraph.
- More app aliases: Chrome/Safari/Firefox/Edge/Arc, VS Code/Cursor/Antigravity/Xcode, Terminal/iTerm, Finder/TextEdit, WhatsApp/Slack/Telegram/Discord, Apple productivity apps, Microsoft Office, Zoom, Teams, Spotify, Notion and more.
- Full-screen screenshot to Desktop.
- System conveniences: volume up/down/mute/unmute, emoji picker, app hiding and Force Quit dialog.
- Developer path handoff: open a known file/folder path in VS Code, Antigravity, or Terminal.
- Quick-action buttons in the UI for common hands-free workflows.

See `COMMANDS.md` for examples.

## Requirements

- macOS 14 or newer
- Xcode 16 or newer recommended
- Ollama running locally
- Qwen3 8B installed as `qwen3:8b`

## Setup

The easiest route is to double-click `setup.command`. It checks Ollama/Qwen and opens the Xcode project.

Or manually:

```bash
ollama pull qwen3:8b
```

Then open `Majesty.xcodeproj`, select **My Mac**, and press Run.

On first launch:
1. Approve Microphone permission.
2. Approve Speech Recognition permission.
3. Go to **System Settings → Privacy & Security → Accessibility** and enable Majesty.
4. Quit/reopen Majesty after granting Accessibility if macOS requires it.
5. Press **Start Majesty**.

For broad file access or screenshots, macOS may additionally request Files & Folders or Screen Recording permission as you use those features.

## Core architecture

```text
Microphone
  ↓
Apple on-device Speech Recognition when available
  ↓
Wake phrase / dictation router
  ↓
Fast command router ─────────────────────┐
  ↓ complex request                     │
macOS Accessibility context             │
  ↓                                     │
Ollama → Qwen3 8B structured JSON plan  │
  ↓                                     │
Safety / confirmation layer             │
  └────────────────────────────────────→ ActionExecutor
                                           ├─ Accessibility/UI
                                           ├─ Keyboard/mouse
                                           ├─ Finder/FileService
                                           ├─ NSWorkspace/apps/URLs
                                           └─ Window management
```

Qwen does **not** receive arbitrary computer access. It can only request action types implemented by Majesty. The host app decides what runs and which actions need confirmation.

## File behavior

Majesty understands standard folder aliases: Home, Desktop, Documents, Downloads, Applications, iCloud Drive, Pictures, Movies, and Music.

For a request such as “open file README”, the assistant uses filename search rather than inventing a path. Default search covers Desktop, Downloads, Documents, iCloud Drive, plus common `Developer`, `Projects`, and `Code` folders if they exist. You can explicitly say “in Home” to search more broadly.

Direct create/copy/move/rename operations refuse to overwrite an existing destination. Move/rename/Trash require spoken confirmation.

## Safety

Confirmation is required before:
- sending the current message
- executing a Terminal command
- quitting an app
- moving/renaming a path
- moving files to Trash

When Majesty asks, wake it and say **confirm** or **cancel**.

## Current limitations

- v0.3 still uses Apple Speech Recognition rather than `whisper.cpp`. On-device recognition is requested when supported.
- Screen understanding is primarily Accessibility-tree based. Custom canvas/video/game/remote-desktop UIs may expose little information.
- Named UI controls depend on labels exposed by the target app. “Click this” at the pointer is the fallback.
- Selected-text AI tools require the current app to expose selected text through Accessibility.
- Contact-specific messaging flows vary by WhatsApp/Google Chat/Slack UI versions; Majesty uses generic Accessibility rather than brittle hard-coded coordinates.
- File search is intentionally local and bounded; it is not an indexer/database.

## Source layout

- `AssistantController.swift` — orchestration, confirmations, dictation, selected-text AI helpers.
- `SpeechService.swift` — wake phrase and dictation recognition.
- `SpeechOutputService.swift` — spoken feedback.
- `AccessibilityService.swift` — screen/UI context, pointer targets, browser URL, selected UI items, window placement.
- `ActionExecutor.swift` — validated Mac actions.
- `FileService.swift` — local Finder/file operations and bounded filename search.
- `FastCommandRouter.swift` — near-instant common commands without the LLM.
- `OllamaClient.swift` — Qwen3 8B structured planning plus local text transforms.
- `SafetyPolicy.swift` — protected actions.
- `AppCatalog.swift` — app aliases and web destinations.
