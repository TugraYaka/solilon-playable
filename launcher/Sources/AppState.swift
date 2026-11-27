import Foundation
import SwiftUI
import AppKit

@MainActor
final class AppState: ObservableObject {
    let engine = Engine()

    @Published var steamRunning = false
    @Published var busy = false
    @Published var games: [Game] = []
    @Published var log = ""
    @Published var perf: [PerfSession] = []
    @Published var engines: [String: GraphicsEngine] = [:]
    @Published var highResolution = false
    @Published var statusMessage = ""

    @AppStorage("metalHUD") var metalHUD = false
    @AppStorage("controllerMode") var controllerModeRaw = ControllerMode.native.rawValue

    var controllerMode: ControllerMode { ControllerMode(rawValue: controllerModeRaw) ?? .native }
    @AppStorage("steamUI") var steamUIRaw = SteamUIRenderer.vulkan.rawValue

    var steamUI: SteamUIRenderer {
        get { SteamUIRenderer(rawValue: steamUIRaw) ?? .vulkan }
        set { steamUIRaw = newValue.rawValue }
    }
    @AppStorage("backend") var backendRaw = Backend.crossover.rawValue

    private var timer: Timer?

    var backend: Backend {
        get { Backend(rawValue: backendRaw) ?? .crossover }
        set {
            backendRaw = newValue.rawValue
            engine.backend = newValue
            highResolution = engine.isHighResolutionEnabled()
            refresh()
        }
    }

    init() {
        engine.backend = Backend(rawValue: UserDefaults.standard.string(forKey: "backend") ?? "") ?? .crossover
        highResolution = engine.isHighResolutionEnabled()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        let args = CommandLine.arguments
        if args.contains("--launch-steam") {
            launchSteam()
        } else if let index = args.firstIndex(of: "--play"), index + 1 < args.count {
            statusMessage = "Launching \(args[index + 1])…"
            engine.spawn(["game", args[index + 1]], env: env)
        }
    }

    func refresh() {
        let engine = engine
        Task.detached {
            let running = engine.isSteamRunning()
            let games = engine.games()
            let log = engine.readLog()
            let perf = engine.perfSessions()
            let engines = engine.graphicsEngines()
            await MainActor.run {
                self.steamRunning = running
                self.games = games
                self.log = log
                self.perf = perf
                self.engines = engines
            }
        }
    }

    private var env: [String: String] { engine.environment(hud: metalHUD, backend: backend, steamUI: steamUI) }

    func launchSteam() {
        statusMessage = "Starting Steam…"
        engine.spawn(["steam"], env: env)
        refreshSoon()
    }

    func graphicsEngine(for game: Game) -> GraphicsEngine { engines[game.id] ?? .d3dmetal }

    func setGraphicsEngine(_ value: GraphicsEngine, for game: Game) {
        let engine = engine
        statusMessage = "\(game.name): \(value.short)"
        Task.detached {
            engine.setGraphicsEngine(value, for: game)
            await MainActor.run { self.refresh() }
        }
    }

    func exitBigPicture() {
        statusMessage = "Leaving Big Picture…"
        engine.spawn(["bigpicture-off"], env: env)
    }

    func play(_ game: Game) {
        statusMessage = "Launching \(game.name)…"
        engine.spawn(["game", game.id], env: env)
        refreshSoon()
    }

    func stopAll() async {
        busy = true
        statusMessage = "Stopping Wine…"
        _ = await engine.run(["kill"], env: env)
        busy = false
        statusMessage = "Stopped"
        refresh()
    }

    func setHighResolution(_ enabled: Bool) async {
        busy = true
        let wasRunning = steamRunning
        statusMessage = "Applying display mode…"
        if wasRunning { _ = await engine.run(["kill"], env: env) }
        _ = await engine.run(["hires", enabled ? "on" : "off"], env: env)
        _ = await engine.run(["kill"], env: env)
        highResolution = engine.isHighResolutionEnabled()
        busy = false
        statusMessage = highResolution ? "High Resolution Mode on" : "High Resolution Mode off"
        if wasRunning { launchSteam() }
    }

    func setControllerMode(_ mode: ControllerMode) async {
        busy = true
        let wasRunning = steamRunning
        statusMessage = "Applying controller mode…"
        _ = await engine.run(["kill"], env: env)
        _ = await engine.run(["controller", mode == .xbox ? "xbox" : "ps"], env: env)
        _ = await engine.run(["kill"], env: env)
        controllerModeRaw = mode.rawValue
        busy = false
        statusMessage = "Controller mode: \(mode.title)"
        if wasRunning { launchSteam() }
    }

    func openDriveC() {
        NSWorkspace.shared.open(engine.driveC)
    }

    func openGameFolder(_ game: Game) {
        NSWorkspace.shared.open(URL(fileURLWithPath: game.libraryPath).appendingPathComponent("steamapps/common"))
    }

    func createReport() {
        let settings = [
            "backend": backend.rawValue,
            "steamUI": steamUI.rawValue,
            "metalHUD": String(metalHUD),
            "highResolution": String(highResolution),
        ]
        if let url = engine.writeReport(settings: settings) {
            statusMessage = "Report saved: \(url.lastPathComponent)"
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            statusMessage = "Could not write report"
        }
    }

    func openLogsFolder() {
        try? FileManager.default.createDirectory(at: engine.logsDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(engine.logsDir)
    }

    func clearLog() {
        try? Data().write(to: engine.logFile)
        refresh()
    }

    private func refreshSoon() {
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            refresh()
        }
    }
}
