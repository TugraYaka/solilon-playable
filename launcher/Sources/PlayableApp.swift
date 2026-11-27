import SwiftUI

@main
struct PlayableApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 860, minHeight: 560)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Stop Wine") { Task { await state.stopAll() } }
                    .keyboardShortcut(".", modifiers: [.command, .shift])
            }
        }
    }
}

enum SidebarItem: String, CaseIterable, Identifiable {
    case library = "Library"
    case settings = "Settings"
    case logs = "Logs"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .library: return "square.grid.2x2.fill"
        case .settings: return "slider.horizontal.3"
        case .logs: return "text.alignleft"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var state: AppState
    @State private var section: SidebarItem = .library

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $section) { item in
                Label(item.rawValue, systemImage: item.icon).tag(item)
            }
            .navigationSplitViewColumnWidth(190)
            .safeAreaInset(edge: .bottom) { StatusCard().padding(12) }
        } detail: {
            ZStack {
                LinearGradient(colors: [Color(red: 0.07, green: 0.08, blue: 0.12), Color(red: 0.04, green: 0.05, blue: 0.08)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                switch section {
                case .library: LibraryView()
                case .settings: SettingsView()
                case .logs: LogsView()
                }
            }
        }
    }
}

struct StatusCard: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(state.steamRunning ? Color.green : Color.gray)
                    .frame(width: 9, height: 9)
                Text(state.steamRunning ? "Steam running" : "Steam stopped")
                    .font(.callout.weight(.medium))
            }
            if state.steamRunning {
                Button { state.exitBigPicture() } label: {
                    Label("Exit Big Picture", systemImage: "rectangle.on.rectangle.slash").frame(maxWidth: .infinity)
                }
                .disabled(state.busy)
                Button(role: .destructive) { Task { await state.stopAll() } } label: {
                    Label("Stop", systemImage: "stop.fill").frame(maxWidth: .infinity)
                }
                .disabled(state.busy)
            } else {
                Button { state.launchSteam() } label: {
                    Label("Launch Steam", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.busy)
            }
            if !state.statusMessage.isEmpty {
                Text(state.statusMessage).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct LibraryView: View {
    @EnvironmentObject var state: AppState
    private let columns = [GridItem(.adaptive(minimum: 220), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Library").font(.largeTitle.bold())
                    Spacer()
                    Button { state.refresh() } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.borderless)
                }
                if state.games.isEmpty {
                    EmptyLibrary()
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(state.games) { GameCard(game: $0) }
                    }
                }
            }
            .padding(28)
        }
    }
}

struct EmptyLibrary: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "gamecontroller").font(.system(size: 44)).foregroundStyle(.secondary)
            Text("No installed games yet").font(.title3.weight(.semibold))
            Text("Install a game from Steam and it will appear here automatically.")
                .foregroundStyle(.secondary)
            if !state.steamRunning {
                Button("Launch Steam") { state.launchSteam() }.buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .background(.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct GameCard: View {
    @EnvironmentObject var state: AppState
    let game: Game

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CoverImage(appID: game.id)
                .frame(height: 104)
                .clipped()
            VStack(alignment: .leading, spacing: 8) {
                Text(game.name).font(.headline).lineLimit(1)
                if game.installed {
                    Text(ByteCountFormatter.string(fromByteCount: game.sizeOnDisk, countStyle: .file))
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button { state.play(game) } label: {
                            Label("Play", systemImage: "play.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        Menu {
                            ForEach(GraphicsEngine.allCases) { option in
                                Button {
                                    state.setGraphicsEngine(option, for: game)
                                } label: {
                                    if state.graphicsEngine(for: game) == option {
                                        Label(option.title, systemImage: "checkmark")
                                    } else {
                                        Text(option.title)
                                    }
                                }
                            }
                        } label: {
                            Label("Engine: \(state.graphicsEngine(for: game).short)", systemImage: "cpu")
                        }
                        .menuStyle(.button)
                        .fixedSize()
                        .help("Choose the graphics engine for this game")
                        Button { state.openGameFolder(game) } label: { Image(systemName: "folder") }
                    }
                } else {
                    ProgressView(value: game.progress)
                    Text("Downloading \(Int(game.progress * 100))%").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(12)
        }
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct CoverImage: View {
    let appID: String

    var body: some View {
        AsyncImage(url: URL(string: "https://cdn.cloudflare.steamstatic.com/steam/apps/\(appID)/header.jpg")) { phase in
            if let image = phase.image {
                image.resizable().aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(colors: [.indigo.opacity(0.6), .blue.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay(Image(systemName: "gamecontroller.fill").font(.largeTitle).foregroundStyle(.white.opacity(0.5)))
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section("Display") {
                Toggle("High Resolution Mode (Retina)", isOn: Binding(
                    get: { state.highResolution },
                    set: { value in Task { await state.setHighResolution(value) } }
                ))
                .disabled(state.busy)
                Text("Renders Windows apps at full Retina resolution with 200% scaling. Turn off for older games that look too small.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Graphics") {
                Picker("Wine runtime / graphics", selection: Binding(
                    get: { state.backend },
                    set: { state.backend = $0 }
                )) {
                    ForEach(Backend.allCases) { Text($0.title).tag($0) }
                }
                Picker("Steam interface renderer", selection: Binding(
                    get: { state.steamUI },
                    set: { state.steamUI = $0 }
                )) {
                    ForEach(SteamUIRenderer.allCases) { Text($0.title).tag($0) }
                }
                .disabled(state.backend != .crossover)
                Text("Games always use D3DMetal for DirectX 11/12. This only changes how the Steam window itself is drawn; restart Steam to apply.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Metal performance HUD (FPS overlay)", isOn: Binding(
                    get: { state.metalHUD },
                    set: { state.metalHUD = $0 }
                ))
                Text("CrossOver Wine runs DX11 and DX12 games through Apple's D3DMetal. Stop Steam before switching; each runtime keeps its own Steam install and login.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Controllers") {
                Picker("PlayStation controllers", selection: Binding(
                    get: { state.controllerMode },
                    set: { value in Task { await state.setControllerMode(value) } }
                )) {
                    ForEach(ControllerMode.allCases) { Text($0.title).tag($0) }
                }
                .disabled(state.busy)
                Text("Native passes the DualSense / DualShock to Steam and games as a PlayStation controller; Steam Input handles games without PlayStation support. Xbox emulation presents it as an Xbox controller to every game. Restarts Steam.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Files") {
                LabeledContent("Wine prefix", value: state.engine.prefix.path)
                Button("Open C: drive in Finder") { state.openDriveC() }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .padding(.top, 20)
    }
}

struct LogsView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Logs").font(.largeTitle.bold())
                Spacer()
                Button("Create Report") { state.createReport() }
                Button("Open Logs Folder") { state.openLogsFolder() }
                Button("Clear Output") { state.clearLog() }
            }
            Text("Performance").font(.title3.bold())
            if state.perf.isEmpty {
                Text("No game sessions recorded yet. FPS is recorded automatically while a DirectX game runs.")
                    .foregroundStyle(.secondary)
            } else {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                    GridRow {
                        Text("Game"); Text("Started"); Text("Length"); Text("Avg FPS"); Text("1% Low"); Text("Min"); Text("Worst Frame")
                    }
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    ForEach(state.perf) { session in
                        GridRow {
                            Text(session.process)
                            Text(session.date, format: .dateTime.month().day().hour().minute())
                            Text("\(session.seconds / 60)m \(session.seconds % 60)s")
                            Text(String(format: "%.0f", session.average)).bold()
                            Text(String(format: "%.0f", session.low1))
                            Text(String(format: "%.0f", session.minimum))
                            Text(String(format: "%.0f ms", session.worstFrameMs))
                        }
                        .font(.system(.body, design: .monospaced))
                    }
                }
                .padding(12)
                .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
            }
            Text("Wine Output").font(.title3.bold())
            ScrollView {
                Text(state.log.isEmpty ? "No output yet." : state.log)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(28)
    }
}
