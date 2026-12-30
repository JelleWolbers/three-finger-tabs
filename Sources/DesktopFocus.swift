import Cocoa

enum DesktopFocus {
    static func isActive() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        return matches(bundleID: app.bundleIdentifier) {
            let finder = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(finder, 0.1)
            var window: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(
                finder, kAXFocusedWindowAttribute as CFString, &window)
            if result == .noValue { return nil }
            guard result == .success, let window,
                  CFGetTypeID(window) == AXUIElementGetTypeID() else { throw LookupError.failed }

            var role: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                window as! AXUIElement, kAXRoleAttribute as CFString, &role
            ) == .success, let role = role as? String else { throw LookupError.failed }
            return role
        }
    }

    private enum LookupError: Error { case failed }

    // Finder can expose the desktop as a scroll area or have no focused window.
    static func matches(bundleID: String?, focusedRole: () throws -> String?) -> Bool {
        guard bundleID == "com.apple.finder" else { return false }
        do {
            let role = try focusedRole()
            return role == nil || role == kAXScrollAreaRole
        } catch {
            return false
        }
    }
}
