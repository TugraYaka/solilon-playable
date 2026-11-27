import Foundation

struct Game: Identifiable, Hashable {
    let id: String
    let name: String
    let installDir: String
    let sizeOnDisk: Int64
    let installed: Bool
    let progress: Double
    let libraryPath: String
}

enum GraphicsEngine: String, CaseIterable, Identifiable {
    case d3dmetal, dxmt, wine
    var id: String { rawValue }
    var title: String {
        switch self {
        case .d3dmetal: return "D3DMetal (DX11/DX12)"
        case .dxmt: return "DXMT (DX11, open source)"
        case .wine: return "WineD3D (OpenGL)"
        }
    }
    var short: String {
        switch self {
        case .d3dmetal: return "D3DMetal"
        case .dxmt: return "DXMT"
        case .wine: return "WineD3D"
        }
    }
}

enum ControllerMode: String, CaseIterable, Identifiable {
    case native, xbox
    var id: String { rawValue }
    var title: String {
        switch self {
        case .native: return "Native (PlayStation)"
        case .xbox: return "Xbox emulation"
        }
    }
}

struct PerfSession: Identifiable, Hashable {
    let id: String
    let process: String
    let date: Date
    let seconds: Int
    let average: Double
    let low1: Double
    let minimum: Double
    let worstFrameMs: Double
}

enum Backend: String, CaseIterable, Identifiable {
    case crossover, dxvk, wined3d
    var id: String { rawValue }
    var title: String {
        switch self {
        case .crossover: return "CrossOver Wine + D3DMetal (DX11/DX12)"
        case .dxvk: return "Legacy: Wine 11.21 + DXVK (DX11)"
        case .wined3d: return "Legacy: Wine 11.21 + WineD3D"
        }
    }
    var prefixName: String { self == .crossover ? "cx" : "steam" }
}

enum SteamUIRenderer: String, CaseIterable, Identifiable {
    case vulkan, d3dmetal
    var id: String { rawValue }
    var title: String {
        switch self {
        case .vulkan: return "Vulkan (MoltenVK)"
        case .d3dmetal: return "D3DMetal (DirectX)"
        }
    }
}

final class Engine {
    let root: URL
    var backend: Backend = .crossover

    init() {
        let bundleParent = Bundle.main.bundleURL.deletingLastPathComponent()
        if FileManager.default.fileExists(atPath: bundleParent.appendingPathComponent("playable.sh").path) {
            root = bundleParent
        } else {
            root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/Playable")
        }
    }

    var script: URL { root.appendingPathComponent("playable.sh") }
    var prefix: URL { root.appendingPathComponent("prefixes/\(backend.prefixName)") }
    var driveC: URL { prefix.appendingPathComponent("drive_c") }
    var steamDir: URL { driveC.appendingPathComponent("Program Files (x86)/Steam") }
    var logFile: URL { root.appendingPathComponent("downloads/launcher.log") }
    var logsDir: URL { root.appendingPathComponent("logs") }
    var gamesConf: URL { root.appendingPathComponent("config/games.conf") }

    func gameDirectory(_ game: Game) -> URL {
        URL(fileURLWithPath: game.libraryPath).appendingPathComponent("steamapps/common").appendingPathComponent(game.installDir)
    }

    func executables(for game: Game) -> [String] {
        let skip = ["crash", "launcher", "redist", "setup", "unins", "helper", "report", "_be", "eac", "vc_", "dotnet", "dxsetup", "ue4prereq", "cefprocess"]
        guard let walker = FileManager.default.enumerator(at: gameDirectory(game), includingPropertiesForKeys: nil) else { return [] }
        var result: Set<String> = []
        for case let url as URL in walker {
            if walker.level > 4 { walker.skipDescendants(); continue }
            let name = url.lastPathComponent.lowercased()
            guard name.hasSuffix(".exe"), !skip.contains(where: { name.contains($0) }) else { continue }
            result.insert(name)
        }
        return result.sorted()
    }

    func graphicsEngines() -> [String: GraphicsEngine] {
        guard let text = try? String(contentsOf: gamesConf, encoding: .utf8) else { return [:] }
        var engines: [String: GraphicsEngine] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.components(separatedBy: "#")
            guard parts.count > 1, let mode = parts[0].components(separatedBy: "PLAYABLE_DX=").last?
                .trimmingCharacters(in: .whitespaces).components(separatedBy: ",").first,
                  let engine = GraphicsEngine(rawValue: mode) else { continue }
            engines[parts[1].trimmingCharacters(in: .whitespaces)] = engine
        }
        return engines
    }

    func setGraphicsEngine(_ engine: GraphicsEngine, for game: Game) {
        let existing = (try? String(contentsOf: gamesConf, encoding: .utf8)) ?? ""
        var lines = existing.split(separator: "\n").map(String.init).filter {
            !($0.components(separatedBy: "#").count > 1 && $0.components(separatedBy: "#")[1].trimmingCharacters(in: .whitespaces) == game.id)
        }
        if engine != .d3dmetal {
            for exe in executables(for: game) { lines.append("\(exe):PLAYABLE_DX=\(engine.rawValue) # \(game.id)") }
        }
        try? FileManager.default.createDirectory(at: gamesConf.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? (lines.joined(separator: "\n") + "\n").write(to: gamesConf, atomically: true, encoding: .utf8)
    }

    func environment(hud: Bool, backend: Backend, steamUI: SteamUIRenderer) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["HUD"] = hud ? "1" : "0"
        env["BACKEND"] = backend.rawValue
        env["STEAM_UI"] = steamUI.rawValue
        return env
    }

    @discardableResult
    func spawn(_ args: [String], env: [String: String]) -> Process? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = [script.path] + args
        process.environment = env
        process.currentDirectoryURL = root
        try? FileManager.default.createDirectory(at: logFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: logFile.path) {
            FileManager.default.createFile(atPath: logFile.path, contents: nil)
        }
        if let handle = try? FileHandle(forWritingTo: logFile) {
            handle.seekToEndOfFile()
            process.standardOutput = handle
            process.standardError = handle
        }
        do {
            try process.run()
            return process
        } catch {
            return nil
        }
    }

    func run(_ args: [String], env: [String: String]) async -> Int32 {
        await withCheckedContinuation { continuation in
            guard let process = spawn(args, env: env) else {
                continuation.resume(returning: -1)
                return
            }
            process.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
        }
    }

    func isSteamRunning() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        process.arguments = ["-f", "Steam.steam\\.exe"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    func isHighResolutionEnabled() -> Bool {
        guard let reg = try? String(contentsOf: prefix.appendingPathComponent("user.reg"), encoding: .utf8) else { return false }
        return reg.contains("\"RetinaMode\"=\"y\"")
    }

    func unixPath(forWindowsPath windowsPath: String) -> URL? {
        let normalized = windowsPath.replacingOccurrences(of: "\\\\", with: "\\")
        guard normalized.count >= 2, normalized.dropFirst().first == ":" else { return nil }
        let letter = normalized.prefix(1).lowercased()
        let rest = normalized.dropFirst(2).split(separator: "\\").map(String.init)
        let drive = prefix.appendingPathComponent("dosdevices/\(letter):").resolvingSymlinksInPath()
        return rest.reduce(drive) { $0.appendingPathComponent($1) }
    }

    func libraryFolders() -> [URL] {
        let vdf = steamDir.appendingPathComponent("steamapps/libraryfolders.vdf")
        var folders = [steamDir]
        if let text = try? String(contentsOf: vdf, encoding: .utf8) {
            for value in Self.values(forKey: "path", in: text) {
                if let url = unixPath(forWindowsPath: value), !folders.contains(url) {
                    folders.append(url)
                }
            }
        }
        return folders
    }

    func games() -> [Game] {
        var result: [Game] = []
        for folder in libraryFolders() {
            let apps = folder.appendingPathComponent("steamapps")
            guard let files = try? FileManager.default.contentsOfDirectory(atPath: apps.path) else { continue }
            for file in files where file.hasPrefix("appmanifest_") && file.hasSuffix(".acf") {
                guard let text = try? String(contentsOf: apps.appendingPathComponent(file), encoding: .utf8) else { continue }
                let field = { (key: String) in Self.values(forKey: key, in: text).first ?? "" }
                let id = field("appid")
                guard !id.isEmpty, id != "228980" else { continue }
                let flags = Int(field("StateFlags")) ?? 0
                let toDownload = Double(field("BytesToDownload")) ?? 0
                let downloaded = Double(field("BytesDownloaded")) ?? 0
                result.append(Game(
                    id: id,
                    name: field("name"),
                    installDir: field("installdir"),
                    sizeOnDisk: Int64(field("SizeOnDisk")) ?? 0,
                    installed: flags == 4,
                    progress: toDownload > 0 ? downloaded / toDownload : (flags == 4 ? 1 : 0),
                    libraryPath: folder.path
                ))
            }
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func readLog(maxBytes: Int = 64_000) -> String {
        guard let handle = try? FileHandle(forReadingFrom: logFile) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let start = size > UInt64(maxBytes) ? size - UInt64(maxBytes) : 0
        try? handle.seek(toOffset: start)
        let data = handle.readDataToEndOfFile()
        return String(decoding: data, as: UTF8.self)
    }

    func perfSessions(limit: Int = 20) -> [PerfSession] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(atPath: logsDir.path) else { return [] }
        let csvs = files.filter { $0.hasPrefix("fps-") && $0.hasSuffix(".csv") }.sorted(by: >).prefix(limit)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return csvs.compactMap { file in
            guard let text = try? String(contentsOf: logsDir.appendingPathComponent(file), encoding: .utf8) else { return nil }
            var fps: [Double] = []
            var worst = 0.0
            for line in text.split(separator: "\n").dropFirst() {
                let parts = line.split(separator: ",")
                guard parts.count == 3, let f = Double(parts[1]), let w = Double(parts[2]) else { continue }
                fps.append(f)
                worst = max(worst, w)
            }
            guard !fps.isEmpty else { return nil }
            let stem = file.dropFirst(4).dropLast(4)
            let date = formatter.date(from: String(stem.prefix(15))) ?? Date.distantPast
            let sorted = fps.sorted()
            return PerfSession(
                id: file,
                process: String(stem.dropFirst(16)),
                date: date,
                seconds: fps.count,
                average: fps.reduce(0, +) / Double(fps.count),
                low1: sorted[Int(Double(sorted.count - 1) * 0.01)],
                minimum: sorted[0],
                worstFrameMs: worst
            )
        }
    }

    func writeReport(settings: [String: String]) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = logsDir.appendingPathComponent("report-\(formatter.string(from: Date())).txt")
        var text = "Solilon Playable report \(Date())\n\n[Settings]\n"
        for (key, value) in settings.sorted(by: { $0.key < $1.key }) { text += "\(key) = \(value)\n" }
        text += "\n[Performance sessions]\n"
        for s in perfSessions() {
            text += String(format: "%@  %@  %ds  avg %.1f  1%%low %.1f  min %.1f  worst frame %.1f ms\n",
                           s.id, s.process, s.seconds, s.average, s.low1, s.minimum, s.worstFrameMs)
        }
        text += "\n[Wine output]\n" + readLog(maxBytes: 200_000)
        try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        return (try? text.write(to: url, atomically: true, encoding: .utf8)) != nil ? url : nil
    }

    static func values(forKey key: String, in text: String) -> [String] {
        let pattern = "\"\(NSRegularExpression.escapedPattern(for: key))\"\\s+\"((?:[^\"\\\\]|\\\\.)*)\""
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        }
    }
}
