// SPDX-License-Identifier: MIT
import SwiftUI
import AppKit

private enum Palette {
    static let background = Color(red: 0.055, green: 0.065, blue: 0.075)
    static let panel = Color(red: 0.105, green: 0.12, blue: 0.13)
    static let accent = Color(red: 0.69, green: 0.89, blue: 0.71)
    static let muted = Color(red: 0.62, green: 0.67, blue: 0.65)
}

private enum Section: String, CaseIterable, Identifiable {
    case preparation = "Preparation"
    case diagnostics = "Diagnostics"
    case installation = "Installation"
    case recovery = "Recovery"
    case updates = "Updates"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .preparation: "shippingbox"
        case .diagnostics: "waveform.path.ecg"
        case .installation: "square.and.arrow.down"
        case .recovery: "cross.case"
        case .updates: "arrow.triangle.2.circlepath"
        }
    }
}

@MainActor final class InstallerModel: ObservableObject {
    @Published var probe = ProbeResult()
    @Published var artifact: Artifact?
    @Published var artifactStatus = "No build checked"
    @Published var cacheStatus = "No verified artifact cached"
    @Published var firmwareStatus = "Owner-supplied firmware not selected"
    @Published var busy = false
    @Published var progress: Double?
    @Published var stage = ""
    @Published var logs: [String] = []
    @Published var githubToken = ""
    var firmwareTree: URL?
    var boardFile: URL?
    private let stamp = ISO8601DateFormatter()

    func log(_ message: String) {
        logs.append("\(stamp.string(from: Date()))  \(message)")
        if logs.count > 300 { logs.removeFirst(logs.count - 300) }
    }
    func start() {
        refreshDevice()
        checkBuild()
    }
    func refreshDevice() {
        log("Starting read-only ADB and Fastboot probe")
        Task {
            let result = await Task.detached { DeviceProbe.probe() }.value
            probe = result
            log("Device probe: \(result.transport); codename \(result.codename); \(result.compatibility)")
        }
    }
    func checkBuild() {
        guard !busy else { return }
        busy = true
        stage = "Checking successful GitHub builds"
        progress = nil
        log(stage)
        Task {
            defer { busy = false; stage = ""; progress = nil }
            do {
                artifact = try await ArtifactService.fetchLatest(token: githubToken.trimmingCharacters(in: .whitespacesAndNewlines))
                if let artifact {
                    artifactStatus = "Successful build artifact: \(artifact.name) · \(ByteCountFormatter.string(fromByteCount: artifact.size_in_bytes, countStyle: .file))"
                    log("Found successful build artifact \(artifact.id)")
                    let directory = CacheService.directory(for: artifact)
                    if FileManager.default.fileExists(atPath: directory.path) {
                        let verification = try await Task.detached { try CacheService.verify(directory) }.value
                        cacheStatus = "Cached · \(verification.checked) SHA-256 checks passed"
                        log("Verified cached artifact: \(verification.checked) files")
                    } else { cacheStatus = "Available to download" }
                } else {
                    artifactStatus = "No successful, unexpired image artifact found"
                    cacheStatus = "No artifact available"
                    log(artifactStatus)
                }
            } catch {
                artifactStatus = error.localizedDescription
                cacheStatus = "Build check unavailable"
                log("Build check failed: \(error.localizedDescription)")
            }
        }
    }
    func download() {
        guard let artifact, !busy else { return }
        busy = true
        stage = "Downloading artifact"
        progress = 0
        log("Downloading build artifact \(artifact.id)")
        Task {
            defer { busy = false; stage = ""; progress = nil }
            var zip: URL?
            do {
                let file = try await ArtifactService.download(artifact, token: githubToken.trimmingCharacters(in: .whitespacesAndNewlines)) { fraction in
                    Task { @MainActor in self.progress = fraction }
                }
                zip = file
                stage = "Extracting and checking SHA-256"
                progress = nil
                log(stage)
                let directory = try await Task.detached { try CacheService.unpack(file, artifact: artifact) }.value
                let verification = try await Task.detached { try CacheService.verify(directory) }.value
                cacheStatus = "Cached · \(verification.checked) SHA-256 checks passed"
                log("Artifact cached and verified; rootfs \(verification.rootfs ? "present" : "missing"), disk \(verification.disk ? "present" : "missing"), boot \(verification.boot ? "present" : "missing")")
            } catch {
                cacheStatus = error.localizedDescription
                log("Artifact preparation failed: \(error.localizedDescription)")
            }
            if let zip { try? FileManager.default.removeItem(at: zip) }
        }
    }
    func selectFirmwareTree() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Select firmware tree"
        if panel.runModal() == .OK { firmwareTree = panel.url; checkFirmware() }
    }
    func selectBoardFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.prompt = "Select board database"
        if panel.runModal() == .OK { boardFile = panel.url; checkFirmware() }
    }
    func checkFirmware() {
        let tree = firmwareTree
        let board = boardFile
        log("Checking local firmware against pinned SHA-256 values")
        Task {
            do {
                let result = try await Task.detached { try FirmwareService.verify(tree: tree, board: board) }.value
                firmwareStatus = result
                log(result)
            } catch {
                firmwareStatus = error.localizedDescription
                log("Firmware check failed: \(error.localizedDescription)")
            }
        }
    }
    func exportReport() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "raven-sunfish-diagnostics.txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let report = """
        Raven Sunfish Installer — diagnostic report
        Generated: \(stamp.string(from: Date()))
        Device: \(probe.transport)
        Model: \(probe.model)
        Codename: \(probe.codename)
        Compatibility: \(probe.compatibility)
        Battery: \(probe.battery)
        Bootloader: \(probe.bootloader)
        Active slot: \(probe.slot)
        Tools: \(probe.tools)
        Build: \(artifactStatus)
        Cache: \(cacheStatus)
        Firmware: \(firmwareStatus)
        Physical installation and recovery writes: disabled pending hardware safety and boot-chain validation.
        Serial numbers, tokens, and local firmware paths are intentionally omitted.

        Logs
        \(logs.joined(separator: "\n"))
        """
        do {
            try report.write(to: url, atomically: true, encoding: .utf8)
            log("Diagnostic report exported")
        } catch { log("Report export failed: \(error.localizedDescription)") }
    }
}

@main struct RavenSunfishInstallerApp: App {
    @StateObject private var model = InstallerModel()
    var body: some Scene {
        WindowGroup("Raven Sunfish Installer") {
            InstallerView().environmentObject(model)
                .frame(minWidth: 980, minHeight: 660)
                .preferredColorScheme(.dark)
                .onAppear { model.start() }
        }
        .windowStyle(.hiddenTitleBar)
    }
}

private struct InstallerView: View {
    @EnvironmentObject var model: InstallerModel
    @State private var selection: Section = .preparation
    @State private var showLogs = false
    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().overlay(Palette.panel)
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        content
                    }
                    .padding(34)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider().overlay(Palette.panel)
                logPanel
            }
        }
        .background(Palette.background)
        .tint(Palette.accent)
    }
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "sun.max.fill").font(.system(size: 26)).foregroundStyle(Palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("RAVEN").font(.system(size: 20, weight: .black, design: .rounded)).tracking(3)
                    Text("SUNFISH INSTALLER").font(.system(size: 10, weight: .semibold)).tracking(1.8).foregroundStyle(Palette.muted)
                }
            }.padding(.bottom, 28)
            ForEach(Section.allCases) { section in
                Button { selection = section } label: {
                    HStack(spacing: 12) {
                        Image(systemName: section.symbol).frame(width: 20)
                        Text(section.rawValue)
                        Spacer()
                    }
                    .font(.system(size: 14, weight: selection == section ? .semibold : .medium))
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(selection == section ? Palette.accent.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(selection == section ? Palette.accent : .white.opacity(0.75))
                }.buttonStyle(.plain)
            }
            Spacer()
            Text("PIXEL 4a · SUNFISH").font(.system(size: 10, weight: .bold)).tracking(1.5).foregroundStyle(Palette.muted)
            Text("EXPERIMENTAL PORT").font(.system(size: 10, weight: .bold)).tracking(1.5).foregroundStyle(.orange)
        }
        .padding(22)
        .frame(width: 235)
        .background(Color(red: 0.075, green: 0.085, blue: 0.095))
    }
    private var header: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(selection.rawValue.uppercased()).font(.system(size: 12, weight: .bold)).tracking(2.5).foregroundStyle(Palette.accent)
            Text(title).font(.system(size: 30, weight: .bold, design: .rounded))
            Text(subtitle).font(.system(size: 14)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var title: String {
        switch selection {
        case .preparation: "Get everything ready"
        case .diagnostics: "Inspect your device"
        case .installation: "Installation"
        case .recovery: "Recovery readiness"
        case .updates: "OS updates"
        }
    }
    private var subtitle: String {
        switch selection {
        case .preparation: "Check the experimental build, verify local firmware, and inspect the connected phone."
        case .diagnostics: "Read-only ADB and Fastboot checks. No reboot, partition read, or write is performed."
        case .installation: "Physical installation remains unavailable while the sunfish boot chain and hardware safety checks are incomplete."
        case .recovery: "Prepare the owner's matching factory image, data backup, and attended rollback plan before any device experiment."
        case .updates: "Review build availability and the verified cache. Device OS updates remain unavailable."
        }
    }
    @ViewBuilder private var content: some View {
        switch selection {
        case .preparation: preparation
        case .diagnostics: diagnostics
        case .installation: installation
        case .recovery: recovery
        case .updates: updates
        }
    }
    private var preparation: some View {
        VStack(spacing: 18) {
            card("Device", "iphone.gen3") {
                row("Connection", model.probe.transport)
                row("Compatibility", model.probe.compatibility)
                row("Tools", model.probe.tools)
                Button("Refresh device") { model.refreshDevice() }.buttonStyle(.borderedProminent)
            }
            card("Successful build", "shippingbox.fill") {
                Text(model.artifactStatus).foregroundStyle(Palette.muted)
                SecureField("GitHub token (optional; Actions read access)", text: $model.githubToken).textFieldStyle(.roundedBorder)
                HStack {
                    Button("Check builds") { model.checkBuild() }.disabled(model.busy)
                    Button("Download & verify") { model.download() }.disabled(model.busy || model.artifact == nil)
                }.buttonStyle(.borderedProminent)
                Text(model.cacheStatus).font(.caption).foregroundStyle(Palette.muted)
            }
            card("Local firmware", "checkmark.shield") {
                Text(model.firmwareStatus).foregroundStyle(Palette.muted)
                HStack {
                    Button("Choose firmware tree") { model.selectFirmwareTree() }
                    Button("Choose board-2.bin") { model.selectBoardFile() }
                }.buttonStyle(.bordered)
                Text("Firmware stays on this Mac. Public build artifacts do not contain proprietary firmware.").font(.caption).foregroundStyle(Palette.muted)
            }
            progressBlock
        }
    }
    private var diagnostics: some View {
        VStack(spacing: 18) {
            card("Connected device", "iphone.gen3") {
                row("Transport", model.probe.transport)
                row("Model", model.probe.model)
                row("Codename", model.probe.codename)
                row("Compatibility", model.probe.compatibility)
                row("Battery", model.probe.battery)
                row("Bootloader", model.probe.bootloader)
                row("Active slot", model.probe.slot)
                Button("Run read-only diagnostics") { model.refreshDevice() }.buttonStyle(.borderedProminent)
            }
            card("Report", "doc.text") {
                Text("Export the displayed findings and logs. Device serial numbers, tokens, and firmware paths are excluded.").foregroundStyle(Palette.muted)
                Button("Export diagnostic report") { model.exportReport() }.buttonStyle(.bordered)
            }
        }
    }
    private var installation: some View {
        VStack(spacing: 18) {
            warning("Installation is disabled", "The port has no verified physical boot, complete release installation path, or approved sunfish partition and rollback runbook. The generic OmaMobile installer rejects sunfish.")
            card("Readiness gates", "list.bullet.clipboard") {
                gate("Exact Pixel 4a model", model.probe.codename == "sunfish")
                gate("Verified image cache", model.cacheStatus.hasPrefix("Cached"))
                gate("Matching local firmware", model.firmwareStatus.contains("verified locally"))
                gate("Physical boot-chain validation", false)
                gate("Partition map and rollback validation", false)
                gate("Hardware safety validation", false)
                Button("Install to device") {}.disabled(true).buttonStyle(.borderedProminent)
            }
        }
    }
    private var recovery: some View {
        VStack(spacing: 18) {
            warning("Recovery writes are disabled", "No physical recovery path has been exercised for this port. Factory restoration can erase user data.")
            card("Readiness checklist", "cross.case") {
                gate("Pixel 4a (sunfish) identified", model.probe.codename == "sunfish")
                gate("Owner's matching factory firmware", false)
                gate("Verified personal data backup", false)
                gate("Original partition and slot record", false)
                gate("Attended rollback procedure", false)
                Text("Keep the exact device's factory image and backup available to its owner. Export a diagnostic report before any future experiment.").foregroundStyle(Palette.muted)
                Button("Export report") { model.exportReport() }.buttonStyle(.bordered)
            }
        }
    }
    private var updates: some View {
        VStack(spacing: 18) {
            card("Build and cache", "arrow.triangle.2.circlepath") {
                row("Latest build", model.artifactStatus)
                row("Local cache", model.cacheStatus)
                Button("Check successful builds") { model.checkBuild() }.disabled(model.busy).buttonStyle(.borderedProminent)
            }
            warning("Device updates are disabled", "There is no validated sunfish installation or update path. Downloading a build only prepares and verifies files on this Mac.")
            progressBlock
        }
    }
    @ViewBuilder private var progressBlock: some View {
        if model.busy {
            card("In progress", "hourglass") {
                Text(model.stage).foregroundStyle(Palette.muted)
                if let progress = model.progress { ProgressView(value: progress).progressViewStyle(.linear) }
                else { ProgressView().progressViewStyle(.linear) }
            }
        }
    }
    private func card<Content: View>(_ name: String, _ symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            Label(name, systemImage: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 16))
    }
    private func row(_ name: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text(name).frame(width: 125, alignment: .leading).foregroundStyle(Palette.muted)
            Text(value).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }.font(.system(size: 13))
    }
    private func gate(_ name: String, _ passed: Bool) -> some View {
        Label(name, systemImage: passed ? "checkmark.circle.fill" : "circle.dashed")
            .foregroundStyle(passed ? Palette.accent : Palette.muted)
            .font(.system(size: 13))
    }
    private func warning(_ heading: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(heading, systemImage: "exclamationmark.triangle.fill").font(.headline).foregroundStyle(.orange)
            Text(text).font(.system(size: 14)).foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(Color.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
    }
    private var logPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { showLogs.toggle() } label: {
                HStack {
                    Image(systemName: "chevron.right").rotationEffect(.degrees(showLogs ? 90 : 0))
                    Text("Activity log").fontWeight(.semibold)
                    Text("\(model.logs.count) entries").foregroundStyle(Palette.muted)
                    Spacer()
                }
            }.buttonStyle(.plain)
            if showLogs {
                ScrollView {
                    Text(model.logs.joined(separator: "\n"))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.frame(height: 150)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
        .background(Color(red: 0.075, green: 0.085, blue: 0.095))
    }
}
