import ScreenCaptureKit
import AppKit
import ImageIO
import UniformTypeIdentifiers

_ = NSApplication.shared
let args = CommandLine.arguments
let sema = DispatchSemaphore(value: 0)
Task {
    do {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        if args.count < 3 {
            for w in content.windows where (w.owningApplication?.applicationName ?? "") == "wine" {
                print(w.windowID, w.owningApplication?.processID ?? 0, w.title ?? "", Int(w.frame.origin.x), Int(w.frame.origin.y), Int(w.frame.width), Int(w.frame.height), w.isOnScreen)
            }
        } else {
            guard let w = content.windows.first(where: { String($0.windowID) == args[1] || (($0.owningApplication?.applicationName ?? "") == "wine" && ($0.title ?? "") == args[1] && $0.isOnScreen) || ("app:" + ($0.owningApplication?.applicationName ?? "") == args[1] && $0.frame.width > 300) }) else {
                print("not found"); exit(1)
            }
            let cfg = SCStreamConfiguration()
            cfg.width = Int(w.frame.width) * 2
            cfg.height = Int(w.frame.height) * 2
            let img = try await SCScreenshotManager.captureImage(contentFilter: SCContentFilter(desktopIndependentWindow: w), configuration: cfg)
            let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(dest, img, nil)
            CGImageDestinationFinalize(dest)
            print("saved", w.windowID, w.frame)
        }
    } catch {
        print("error", error)
    }
    sema.signal()
}
sema.wait()
