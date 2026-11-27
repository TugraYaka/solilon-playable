import ScreenCaptureKit
import AppKit
_ = NSApplication.shared
let sema = DispatchSemaphore(value: 0)
Task {
    if let c = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false) {
        for w in c.windows where (w.owningApplication?.bundleIdentifier ?? "").contains("playable") {
            print(w.windowID, w.owningApplication?.applicationName ?? "-", w.title ?? "", w.frame, w.isOnScreen)
        }
    }
    sema.signal()
}
sema.wait()
