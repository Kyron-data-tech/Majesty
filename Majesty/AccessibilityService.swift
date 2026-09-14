import AppKit
import ApplicationServices
import Foundation

final class AccessibilityService {
    func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func captureContext() -> ScreenContext {
        let workspace = NSWorkspace.shared
        let front = workspace.frontmostApplication
        let activeApp = front?.localizedName ?? "Unknown"
        let bundle = front?.bundleIdentifier
        let pid = front?.processIdentifier ?? 0
        let appElement = AXUIElementCreateApplication(pid)

        let focusedWindow = elementAttribute(appElement, kAXFocusedWindowAttribute)
        let focusedElement = elementAttribute(appElement, kAXFocusedUIElementAttribute)

        let windowTitle = stringAttribute(focusedWindow, kAXTitleAttribute)
        let focusedRole = stringAttribute(focusedElement, kAXRoleAttribute)
        let focusedTitle = firstNonEmpty(
            stringAttribute(focusedElement, kAXTitleAttribute),
            stringAttribute(focusedElement, kAXDescriptionAttribute)
        )
        let focusedValue = limited(stringAttribute(focusedElement, kAXValueAttribute), 700)
        let selectedText = limited(stringAttribute(focusedElement, kAXSelectedTextAttribute), 1800)

        let point = CGEvent(source: nil)?.location ?? .zero
        let system = AXUIElementCreateSystemWide()
        var pointerElement: AXUIElement?
        let pointerResult = AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &pointerElement)
        let underCursor = pointerResult == .success ? pointerElement : nil

        let clipboard = NSPasteboard.general.string(forType: .string)
        let visible = focusedWindow.map { collectActionableElements(from: $0, limit: 65) } ?? []
        let selected = focusedWindow.map { collectSelectedElements(from: $0, limit: 14) } ?? []
        let browserURL = focusedWindow.flatMap { findBrowserURL(in: $0) }

        return ScreenContext(
            activeApp: activeApp,
            bundleIdentifier: bundle,
            windowTitle: windowTitle,
            browserURL: browserURL,
            focusedRole: focusedRole,
            focusedTitle: focusedTitle,
            focusedValue: focusedValue,
            selectedText: selectedText,
            clipboardText: limited(clipboard, 700),
            cursorX: point.x,
            cursorY: point.y,
            cursorElementRole: stringAttribute(underCursor, kAXRoleAttribute),
            cursorElementTitle: firstNonEmpty(stringAttribute(underCursor, kAXTitleAttribute), stringAttribute(underCursor, kAXDescriptionAttribute)),
            cursorElementValue: limited(stringAttribute(underCursor, kAXValueAttribute), 500),
            selectedUIElements: selected,
            visibleElements: visible
        )
    }

    func pressElementUnderCursor() -> Bool {
        let point = CGEvent(source: nil)?.location ?? .zero
        let system = AXUIElementCreateSystemWide()
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &element) == .success,
              let element else { return false }
        return press(element)
    }

    func pressVisibleElement(named target: String) -> Bool {
        guard let window = focusedWindow(), let element = findElement(in: window, matching: target, limit: 500) else { return false }
        return press(element)
    }

    func focusVisibleElement(named target: String) -> Bool {
        guard let window = focusedWindow(), let element = findElement(in: window, matching: target, limit: 500) else { return false }
        let result = AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        if result == .success { return true }
        return press(element)
    }

    func setValueOfVisibleElement(named target: String, value: String) -> Bool {
        guard let window = focusedWindow(), let element = findElement(in: window, matching: target, limit: 500) else { return false }
        let result = AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, value as CFTypeRef)
        return result == .success
    }

    func maximizeFocusedWindow() -> Bool {
        guard let window = focusedWindow(), let display = displayForFocusedWindow() else { return false }
        var frame = CGDisplayBounds(display)
        frame.origin.y += 28
        frame.size.height = max(200, frame.size.height - 28)
        return setFrame(frame, for: window)
    }

    func tileFocusedWindowLeft() -> Bool {
        guard let window = focusedWindow(), let display = displayForFocusedWindow() else { return false }
        var frame = CGDisplayBounds(display)
        frame.origin.y += 28
        frame.size.height = max(200, frame.size.height - 28)
        frame.size.width /= 2
        return setFrame(frame, for: window)
    }

    func tileFocusedWindowRight() -> Bool {
        guard let window = focusedWindow(), let display = displayForFocusedWindow() else { return false }
        var frame = CGDisplayBounds(display)
        frame.origin.y += 28
        frame.size.height = max(200, frame.size.height - 28)
        frame.size.width /= 2
        frame.origin.x += frame.size.width
        return setFrame(frame, for: window)
    }

    func centerFocusedWindow() -> Bool {
        guard let window = focusedWindow(), let current = frame(of: window), let display = displayForFocusedWindow() else { return false }
        let bounds = CGDisplayBounds(display)
        let width = min(current.width, bounds.width * 0.9)
        let height = min(current.height, bounds.height * 0.88)
        let frame = CGRect(
            x: bounds.midX - width / 2,
            y: bounds.midY - height / 2,
            width: width,
            height: height
        )
        return setFrame(frame, for: window)
    }

    func moveFocusedWindowToNextDisplay() -> Bool {
        guard let window = focusedWindow(), let current = frame(of: window) else { return false }
        let displays = activeDisplays()
        guard displays.count > 1 else { return false }
        let currentDisplay = displayFor(rect: current, displays: displays) ?? displays[0]
        guard let index = displays.firstIndex(of: currentDisplay) else { return false }
        let next = displays[(index + 1) % displays.count]
        let oldBounds = CGDisplayBounds(currentDisplay)
        let newBounds = CGDisplayBounds(next)

        let relativeX = oldBounds.width > 0 ? (current.midX - oldBounds.minX) / oldBounds.width : 0.5
        let relativeY = oldBounds.height > 0 ? (current.midY - oldBounds.minY) / oldBounds.height : 0.5
        let width = min(current.width, newBounds.width * 0.92)
        let height = min(current.height, newBounds.height * 0.88)
        var x = newBounds.minX + newBounds.width * relativeX - width / 2
        var y = newBounds.minY + newBounds.height * relativeY - height / 2
        x = min(max(x, newBounds.minX), newBounds.maxX - width)
        y = min(max(y, newBounds.minY + 28), newBounds.maxY - height)
        return setFrame(CGRect(x: x, y: y, width: width, height: height), for: window)
    }

    private func focusedWindow() -> AXUIElement? {
        guard let front = NSWorkspace.shared.frontmostApplication else { return nil }
        return elementAttribute(AXUIElementCreateApplication(front.processIdentifier), kAXFocusedWindowAttribute)
    }

    private func press(_ element: AXUIElement) -> Bool {
        let actions = actionNames(element)
        if actions.contains(kAXPressAction as String) {
            return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
        }
        if actions.contains(kAXConfirmAction as String) {
            return AXUIElementPerformAction(element, kAXConfirmAction as CFString) == .success
        }
        return false
    }

    private func findElement(in root: AXUIElement, matching target: String, limit: Int) -> AXUIElement? {
        let wanted = normalize(target)
        guard !wanted.isEmpty else { return nil }
        var queue: [AXUIElement] = [root]
        var visited = 0
        var best: (score: Int, element: AXUIElement)?

        while !queue.isEmpty && visited < limit {
            let element = queue.removeFirst()
            visited += 1
            let role = stringAttribute(element, kAXRoleAttribute) ?? ""
            let title = stringAttribute(element, kAXTitleAttribute) ?? ""
            let description = stringAttribute(element, kAXDescriptionAttribute) ?? ""
            let value = stringAttribute(element, kAXValueAttribute) ?? ""
            let candidates = [title, description, value].map(normalize).filter { !$0.isEmpty }

            var score = 0
            for candidate in candidates {
                if candidate == wanted { score = max(score, 100) }
                else if candidate.hasPrefix(wanted) { score = max(score, 80) }
                else if candidate.contains(wanted) { score = max(score, 60) }
                else if wanted.contains(candidate), candidate.count > 3 { score = max(score, 35) }
            }
            if isActionableRole(role) { score += 10 }
            if score > (best?.score ?? 0) { best = (score, element) }
            if score >= 110 { return element }

            queue.append(contentsOf: childElements(element))
        }
        return (best?.score ?? 0) >= 45 ? best?.element : nil
    }

    private func collectActionableElements(from root: AXUIElement, limit: Int) -> [UIElementSummary] {
        var result: [UIElementSummary] = []
        var queue: [AXUIElement] = [root]
        var visited = 0
        var seen = Set<UIElementSummary>()

        while !queue.isEmpty && result.count < limit && visited < 650 {
            let element = queue.removeFirst()
            visited += 1
            let role = stringAttribute(element, kAXRoleAttribute) ?? ""
            let title = limited(stringAttribute(element, kAXTitleAttribute), 140)
            let description = limited(stringAttribute(element, kAXDescriptionAttribute), 140)
            let value = limited(stringAttribute(element, kAXValueAttribute), 140)
            let actions = actionNames(element)

            let informative = isActionableRole(role) || !actions.isEmpty || role == kAXTextFieldRole as String || role == kAXTextAreaRole as String
            let hasText = [title, description, value].contains { ($0?.isEmpty == false) }
            if informative && hasText {
                let summary = UIElementSummary(role: role, title: title, value: value, description: description)
                if seen.insert(summary).inserted { result.append(summary) }
            }
            queue.append(contentsOf: childElements(element))
        }
        return result
    }

    private func collectSelectedElements(from root: AXUIElement, limit: Int) -> [UIElementSummary] {
        var result: [UIElementSummary] = []
        var queue: [AXUIElement] = [root]
        var visited = 0
        var seen = Set<UIElementSummary>()

        while !queue.isEmpty && result.count < limit && visited < 700 {
            let element = queue.removeFirst()
            visited += 1

            if boolAttribute(element, kAXSelectedAttribute) == true {
                let summary = UIElementSummary(
                    role: stringAttribute(element, kAXRoleAttribute) ?? "selected",
                    title: limited(stringAttribute(element, kAXTitleAttribute), 180),
                    value: limited(stringAttribute(element, kAXValueAttribute), 180),
                    description: limited(firstNonEmpty(stringAttribute(element, kAXDescriptionAttribute), stringAttribute(element, kAXURLAttribute)), 220)
                )
                if [summary.title, summary.value, summary.description].contains(where: { $0?.isEmpty == false }), seen.insert(summary).inserted {
                    result.append(summary)
                }
            }

            if let selectedChildren = elementArrayAttribute(element, kAXSelectedChildrenAttribute) {
                for child in selectedChildren {
                    let summary = UIElementSummary(
                        role: stringAttribute(child, kAXRoleAttribute) ?? "selected",
                        title: limited(stringAttribute(child, kAXTitleAttribute), 180),
                        value: limited(stringAttribute(child, kAXValueAttribute), 180),
                        description: limited(firstNonEmpty(stringAttribute(child, kAXDescriptionAttribute), stringAttribute(child, kAXURLAttribute)), 220)
                    )
                    if [summary.title, summary.value, summary.description].contains(where: { $0?.isEmpty == false }), seen.insert(summary).inserted {
                        result.append(summary)
                    }
                }
            }
            queue.append(contentsOf: childElements(element))
        }
        return result
    }

    private func findBrowserURL(in root: AXUIElement) -> String? {
        var queue: [AXUIElement] = [root]
        var visited = 0
        while !queue.isEmpty && visited < 350 {
            let element = queue.removeFirst()
            visited += 1
            let role = stringAttribute(element, kAXRoleAttribute) ?? ""
            if let directURL = stringAttribute(element, kAXURLAttribute), directURL.hasPrefix("http") {
                return limited(directURL, 1200)
            }
            if role == kAXTextFieldRole as String || role == kAXComboBoxRole as String {
                let title = normalize(stringAttribute(element, kAXTitleAttribute) ?? "")
                let description = normalize(stringAttribute(element, kAXDescriptionAttribute) ?? "")
                let value = stringAttribute(element, kAXValueAttribute) ?? ""
                let looksLikeAddressControl = title.contains("address") || description.contains("address") || description.contains("location") || description.contains("search")
                let looksLikeURL = value.hasPrefix("http://") || value.hasPrefix("https://") || value.hasPrefix("chrome://") || value.hasPrefix("file://")
                if looksLikeURL && (looksLikeAddressControl || value.contains(".")) { return limited(value, 1200) }
            }
            queue.append(contentsOf: childElements(element))
        }
        return nil
    }

    private func isActionableRole(_ role: String) -> Bool {
        let roles: Set<String> = [
            kAXButtonRole as String,
            kAXLinkRole as String,
            kAXMenuItemRole as String,
            kAXCheckBoxRole as String,
            kAXRadioButtonRole as String,
            kAXPopUpButtonRole as String,
            kAXComboBoxRole as String,
            kAXTextFieldRole as String,
            kAXTextAreaRole as String,
            kAXTabGroupRole as String,
            kAXRowRole as String
        ]
        return roles.contains(role)
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        guard let position = pointAttribute(element, kAXPositionAttribute), let size = sizeAttribute(element, kAXSizeAttribute) else { return nil }
        return CGRect(origin: position, size: size)
    }

    private func setFrame(_ frame: CGRect, for element: AXUIElement) -> Bool {
        var point = frame.origin
        var size = frame.size
        guard let positionValue = AXValueCreate(.cgPoint, &point), let sizeValue = AXValueCreate(.cgSize, &size) else { return false }
        let positionResult = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, positionValue)
        let sizeResult = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
        return positionResult == .success && sizeResult == .success
    }

    private func displayForFocusedWindow() -> CGDirectDisplayID? {
        guard let window = focusedWindow(), let rect = frame(of: window) else { return CGMainDisplayID() }
        return displayFor(rect: rect, displays: activeDisplays())
    }

    private func displayFor(rect: CGRect, displays: [CGDirectDisplayID]) -> CGDirectDisplayID? {
        displays.max { left, right in
            intersectionArea(rect, CGDisplayBounds(left)) < intersectionArea(rect, CGDisplayBounds(right))
        }
    }

    private func intersectionArea(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let i = a.intersection(b)
        return i.isNull ? 0 : i.width * i.height
    }

    private func activeDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [CGMainDisplayID()] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return [CGMainDisplayID()] }
        return Array(displays.prefix(Int(count)))
    }

    private func childElements(_ element: AXUIElement) -> [AXUIElement] {
        elementArrayAttribute(element, kAXChildrenAttribute) ?? []
    }

    private func elementArrayAttribute(_ element: AXUIElement?, _ attribute: String) -> [AXUIElement]? {
        guard let value = rawAttribute(element, attribute), CFGetTypeID(value) == CFArrayGetTypeID() else { return nil }
        return value as? [AXUIElement]
    }

    private func actionNames(_ element: AXUIElement?) -> [String] {
        guard let element else { return [] }
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
        return names as? [String] ?? []
    }

    private func elementAttribute(_ element: AXUIElement?, _ attribute: String) -> AXUIElement? {
        guard let value = rawAttribute(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    private func stringAttribute(_ element: AXUIElement?, _ attribute: String) -> String? {
        guard let value = rawAttribute(element, attribute) else { return nil }
        if let string = value as? String { return string }
        if let attributed = value as? NSAttributedString { return attributed.string }
        if let url = value as? URL { return url.isFileURL ? url.path : url.absoluteString }
        if let url = value as? NSURL {
            let swiftURL = url as URL
            return swiftURL.isFileURL ? swiftURL.path : swiftURL.absoluteString
        }
        return nil
    }

    private func boolAttribute(_ element: AXUIElement?, _ attribute: String) -> Bool? {
        guard let value = rawAttribute(element, attribute) else { return nil }
        if let bool = value as? Bool { return bool }
        if CFGetTypeID(value) == CFBooleanGetTypeID() { return CFBooleanGetValue(unsafeBitCast(value, to: CFBoolean.self)) }
        return nil
    }

    private func pointAttribute(_ element: AXUIElement?, _ attribute: String) -> CGPoint? {
        guard let raw = rawAttribute(element, attribute), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeBitCast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cgPoint else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value, .cgPoint, &point) ? point : nil
    }

    private func sizeAttribute(_ element: AXUIElement?, _ attribute: String) -> CGSize? {
        guard let raw = rawAttribute(element, attribute), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeBitCast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cgSize else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value, .cgSize, &size) ? size : nil
    }

    private func rawAttribute(_ element: AXUIElement?, _ attribute: String) -> CFTypeRef? {
        guard let element else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private func normalize(_ value: String) -> String {
        value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private func limited(_ value: String?, _ count: Int) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return String(value.prefix(count))
    }

    private func firstNonEmpty(_ values: String?...) -> String? {
        values.first { ($0?.isEmpty == false) } ?? nil
    }
}
