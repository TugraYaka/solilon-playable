import ScreenCaptureKit
import AppKit
import ImageIO
import UniformTypeIdentifiers

_ = NSApplication.shared
let args = CommandLine.arguments
let title = args[1]
let outDir = args[2]
let seconds = Double(args.count > 3 ? args[3] : "40") ?? 40
let sema = DispatchSemaphore(value: 0)

Task {
    do {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let w = content.windows.first(where: { ($0.owningApplication?.applicationName ?? "") == "wine" && ($0.title ?? "") == title }) else {
            print("not found"); exit(1)
        }
        let cfg = SCStreamConfiguration()
        cfg.width = Int(w.frame.width)
        cfg.height = Int(w.frame.height)
        let filter = SCContentFilter(desktopIndependentWindow: w)
        let start = Date()
        var n = 0
        while Date().timeIntervalSince(start) < seconds {
            let t = Date().timeIntervalSince(start)
            let img = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
            let url = URL(fileURLWithPath: String(format: "%@/f%04d_%06.0f.png", outDir, n, t * 1000))
            let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(dest, img, nil)
            CGImageDestinationFinalize(dest)
            n += 1
        }
        print("frames", n)
    } catch {
        print("error", error)
    }
    sema.signal()
}
sema.wait()
