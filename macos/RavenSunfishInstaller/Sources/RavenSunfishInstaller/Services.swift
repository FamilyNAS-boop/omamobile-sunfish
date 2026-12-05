// SPDX-License-Identifier: MIT
import Foundation
import CryptoKit

struct ProbeResult {
    var transport = "Not detected"
    var model = "Unknown"
    var codename = "Unknown"
    var compatibility = "Connect a Pixel 4a to check compatibility."
    var battery = "Unavailable"
    var bootloader = "Unavailable"
    var slot = "Unavailable"
    var tools = ""
}

enum InstallerError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        if case .message(let value) = self { return value }
        return nil
    }
}

enum ReadOnlyCommand {
    static func executable(_ name: String) -> URL? {
        ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin"].map { URL(fileURLWithPath: $0).appendingPathComponent(name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    static func run(_ name: String, _ arguments: [String], timeoutSeconds: Double = 15) throws -> String {
        guard allowed(name, arguments) else { throw InstallerError.message("Command is outside the read-only allowlist.") }
        guard let url = executable(name) else { throw InstallerError.message("\(name) is not installed. Install Android platform tools, then refresh.") }
        let process = Process()
        process.executableURL = url
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        DispatchQueue.global().asyncAfter(deadline: .now() + timeoutSeconds) {
            if process.isRunning { process.terminate() }
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""
        guard process.terminationStatus == 0 else {
            let guidance = name == "adb" || name == "fastboot" ? " Check the cable, USB authorization, and platform tools." : " Check the archive and available disk space."
            throw InstallerError.message("\(name) failed or timed out." + guidance)
        }
        return text
    }

    static func allowed(_ name: String, _ arguments: [String]) -> Bool {
        switch name {
        case "adb":
            if arguments == ["devices"] { return true }
            guard arguments.count >= 5, arguments[0] == "-s", !arguments[1].isEmpty, arguments[2] == "shell" else { return false }
            return arguments == ["-s", arguments[1], "shell", "getprop", "ro.product.device"]
                || arguments == ["-s", arguments[1], "shell", "getprop", "ro.product.model"]
                || arguments == ["-s", arguments[1], "shell", "dumpsys", "battery"]
        case "fastboot":
            if arguments == ["devices"] { return true }
            return arguments.count == 4 && arguments[0] == "-s" && !arguments[1].isEmpty
                && arguments[2] == "getvar" && ["product", "unlocked", "current-slot"].contains(arguments[3])
        case "unzip": return arguments.count == 2 && arguments[0] == "-Z1"
        case "ditto": return arguments.count == 4 && arguments[0...1] == ["-x", "-k"]
        default: return false
        }
    }
}

enum DeviceProbe {
    static func probe() -> ProbeResult {
        var result = ProbeResult()
        let adb = ReadOnlyCommand.executable("adb") != nil
        let fastboot = ReadOnlyCommand.executable("fastboot") != nil
        result.tools = "ADB \(adb ? "ready" : "missing") · Fastboot \(fastboot ? "ready" : "missing")"
        if adb, let output = try? ReadOnlyCommand.run("adb", ["devices"]) {
            let entries = output.split(separator: "\n").dropFirst().map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            if entries.count > 1 {
                result.compatibility = "Multiple ADB devices found. Connect one phone only."
                return result
            }
            if let entry = entries.first {
                let fields = entry.split(whereSeparator: \.isWhitespace).map(String.init)
                if fields.count >= 2, fields[1] == "unauthorized" {
                    result.transport = "ADB authorization needed"
                    result.compatibility = "Unlock the phone and authorize this Mac for USB debugging."
                    return result
                }
                if fields.count >= 2, fields[1] == "device" {
                    let serial = fields[0]
                    result.transport = "ADB connected"
                    result.codename = value(try? ReadOnlyCommand.run("adb", ["-s", serial, "shell", "getprop", "ro.product.device"]))
                    result.model = value(try? ReadOnlyCommand.run("adb", ["-s", serial, "shell", "getprop", "ro.product.model"]))
                    if let battery = try? ReadOnlyCommand.run("adb", ["-s", serial, "shell", "dumpsys", "battery"]) {
                        let level = battery.split(separator: "\n").map(String.init).first { $0.trimmingCharacters(in: .whitespaces).hasPrefix("level:") }
                        if let level, let number = Int(level.split(separator: ":").last?.trimmingCharacters(in: .whitespaces) ?? ""), (0...100).contains(number) {
                            result.battery = "\(number)% (Android reported)"
                        }
                    }
                    result.compatibility = result.codename == "sunfish" ? "Pixel 4a (sunfish) detected. Physical installation is not validated." : "Unsupported device. Only Pixel 4a (sunfish) is in scope."
                    return result
                }
            }
        }
        if fastboot, let output = try? ReadOnlyCommand.run("fastboot", ["devices"]) {
            let entries = output.split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            if entries.count > 1 {
                result.compatibility = "Multiple Fastboot devices found. Connect one phone only."
                return result
            }
            if let entry = entries.first, let serial = entry.split(whereSeparator: \.isWhitespace).first.map(String.init) {
                result.transport = "Fastboot connected"
                result.codename = variable(serial, "product")
                result.model = result.codename == "sunfish" ? "Google Pixel 4a" : "Unknown"
                let unlocked = variable(serial, "unlocked")
                result.bootloader = unlocked == "yes" ? "Unlocked" : unlocked == "no" ? "Locked" : "Unavailable"
                result.slot = variable(serial, "current-slot")
                result.compatibility = result.codename == "sunfish" ? "Pixel 4a (sunfish) detected. Physical installation is not validated." : "Unsupported device. Only Pixel 4a (sunfish) is in scope."
                return result
            }
        }
        if !adb && !fastboot { result.compatibility = "Android platform tools are missing. Install ADB and Fastboot to detect a device." }
        return result
    }

    private static func value(_ raw: String?) -> String {
        let trimmed = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unavailable" : trimmed
    }

    private static func variable(_ serial: String, _ name: String) -> String {
        guard let raw = try? ReadOnlyCommand.run("fastboot", ["-s", serial, "getvar", name]) else { return "Unavailable" }
        for line in raw.split(separator: "\n") {
            let clean = line.replacingOccurrences(of: "(bootloader)", with: "").trimmingCharacters(in: .whitespaces)
            if clean.hasPrefix("\(name):") {
                return value(String(clean.dropFirst(name.count + 1)))
            }
        }
        return "Unavailable"
    }
}

struct Artifact: Decodable, Identifiable {
    let id: Int64
    let name: String
    let size_in_bytes: Int64
    let expired: Bool
    let archive_download_url: URL
}

private struct RunsEnvelope: Decodable { let workflow_runs: [Run] }
private struct Run: Decodable { let id: Int64; let head_branch: String?; let conclusion: String? }
private struct ArtifactsEnvelope: Decodable { let artifacts: [Artifact] }

enum ArtifactService {
    static let api = "https://api.github.com/repos/FamilyNAS-boop/omamobile-sunfish"
    static func fetchLatest(token: String) async throws -> Artifact? {
        let url = URL(string: "\(api)/actions/workflows/sunfish-arm64-build.yml/runs?branch=port%2Fsunfish&status=success&per_page=20")!
        let runs: RunsEnvelope = try await request(url, token: token)
        for run in runs.workflow_runs where run.head_branch == "port/sunfish" && run.conclusion == "success" {
            let url = URL(string: "\(api)/actions/runs/\(run.id)/artifacts?per_page=100")!
            let envelope: ArtifactsEnvelope = try await request(url, token: token)
            if let artifact = envelope.artifacts.first(where: { $0.name == "sunfish-experimental-\(run.id)" && !$0.expired }) {
                return artifact
            }
        }
        return nil
    }

    private static func request<T: Decodable>(_ url: URL, token: String) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("RavenSunfishInstaller", forHTTPHeaderField: "User-Agent")
        if !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw InstallerError.message("GitHub returned HTTP \(code). Check network access or provide a GitHub token with Actions read access.")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func download(_ artifact: Artifact, token: String, progress: @escaping (Double) -> Void) async throws -> URL {
        var request = URLRequest(url: artifact.archive_download_url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("RavenSunfishInstaller", forHTTPHeaderField: "User-Agent")
        if !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let downloader = DownloadObserver(progress: progress)
        let (temporary, response) = try await downloader.download(request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            try? FileManager.default.removeItem(at: temporary)
            throw InstallerError.message("Artifact download failed. A GitHub token with Actions read access may be required.")
        }
        return temporary
    }
}

private final class DownloadObserver: NSObject, URLSessionDownloadDelegate {
    let progress: (Double) -> Void
    private var continuation: CheckedContinuation<(URL, URLResponse), Error>?
    private var session: URLSession?
    init(progress: @escaping (Double) -> Void) { self.progress = progress }
    func download(_ request: URLRequest) async throws -> (URL, URLResponse) {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
            self.session = session
            session.downloadTask(with: request).resume()
        }
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if totalBytesExpectedToWrite > 0 { progress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)) }
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        do {
            let destination = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".zip")
            try FileManager.default.moveItem(at: location, to: destination)
            if let response = downloadTask.response { continuation?.resume(returning: (destination, response)) }
            else { continuation?.resume(throwing: InstallerError.message("Artifact download returned no response.")) }
        } catch { continuation?.resume(throwing: error) }
        continuation = nil
        self.session?.finishTasksAndInvalidate()
        self.session = nil
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { continuation?.resume(throwing: error); continuation = nil; self.session?.invalidateAndCancel(); self.session = nil }
    }
}

struct Verification {
    let checked: Int
    let rootfs: Bool
    let disk: Bool
    let boot: Bool
}

enum CacheService {
    static var root: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("RavenSunfishInstaller/artifacts", isDirectory: true)
    }
    static func directory(for artifact: Artifact) -> URL { root.appendingPathComponent(String(artifact.id), isDirectory: true) }
    static func unpack(_ zip: URL, artifact: Artifact) throws -> URL {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let destination = directory(for: artifact)
        let staging = root.appendingPathComponent(".\(artifact.id)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            let entries = try ReadOnlyCommand.run("unzip", ["-Z1", zip.path], timeoutSeconds: 60)
            for entry in entries.split(separator: "\n") {
                let name = String(entry)
                guard !name.hasPrefix("/"), !name.split(separator: "/").contains(".."), !name.contains("\\") else {
                    throw InstallerError.message("Archive has an unsafe path.")
                }
            }
            _ = try ReadOnlyCommand.run("ditto", ["-x", "-k", zip.path, staging.path], timeoutSeconds: 3600)
            _ = try verify(staging)
            if FileManager.default.fileExists(atPath: destination.path) { try FileManager.default.removeItem(at: destination) }
            try FileManager.default.moveItem(at: staging, to: destination)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
    }
    static func verify(_ directory: URL) throws -> Verification {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else {
            throw InstallerError.message("Cannot inspect artifact cache.")
        }
        var files: [URL] = []
        for case let file as URL in enumerator {
            if try file.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true {
                throw InstallerError.message("Artifact contains a symbolic link; verification stopped.")
            }
            if file.lastPathComponent == "SHA256SUMS" { files.append(file) }
        }
        guard !files.isEmpty else { throw InstallerError.message("Artifact has no SHA256SUMS manifest.") }
        var checked = 0
        var names: [String] = []
        for manifest in files {
            let content = try String(contentsOf: manifest, encoding: .utf8)
            for line in content.split(separator: "\n") {
                let text = String(line)
                guard text.count > 66 else { throw InstallerError.message("Malformed checksum manifest.") }
                let hash = String(text.prefix(64)).lowercased()
                guard hash.count == 64, hash.allSatisfy({ $0.isHexDigit }), text.dropFirst(64).hasPrefix("  ") || text.dropFirst(64).hasPrefix(" *") else {
                    throw InstallerError.message("Malformed checksum manifest.")
                }
                let name = String(text.dropFirst(66))
                guard !name.isEmpty, !name.hasPrefix("/"), !name.split(separator: "/").contains(".."), !name.contains("\\") else {
                    throw InstallerError.message("Unsafe checksum path.")
                }
                let target = manifest.deletingLastPathComponent().appendingPathComponent(name).standardizedFileURL
                guard target.path.hasPrefix(directory.standardizedFileURL.path + "/"), fm.fileExists(atPath: target.path),
                      try target.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
                    throw InstallerError.message("A checksum-listed file is missing.")
                }
                guard try sha256(target) == hash else { throw InstallerError.message("SHA-256 mismatch for \(name). Cache was not accepted.") }
                checked += 1
                names.append(name)
            }
        }
        guard checked > 0 else { throw InstallerError.message("Checksum manifest is empty.") }
        return Verification(checked: checked,
            rootfs: names.contains { $0.hasPrefix("omamobile-rootfs-sunfish-") && $0.hasSuffix(".img.zst") },
            disk: names.contains("sunfish-nested.img.zst"), boot: names.contains("sunfish-uboot.img"))
    }
    static func sha256(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var digest = SHA256()
        while true {
            let data = try handle.read(upToCount: 4 * 1024 * 1024) ?? Data()
            if data.isEmpty { break }
            digest.update(data: data)
        }
        return digest.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

enum FirmwareService {
    static let boardHash = "051607c79e6f26c68076bcdada3a77b762aadcc368ce89eee38c2531893bbc63"
    static func verify(tree: URL?, board: URL?) throws -> String {
        guard let tree, let board else { return "Owner-supplied firmware tree and WCN3990 board database are required. No firmware is included in public artifacts." }
        guard let manifest = Bundle.module.url(forResource: "device", withExtension: "sha256") else { throw InstallerError.message("Bundled firmware checksum list is missing.") }
        let lines = try String(contentsOf: manifest, encoding: .utf8).split(separator: "\n")
        var count = 0
        for line in lines {
            let fields = line.split(maxSplits: 1, whereSeparator: \.isWhitespace)
            guard fields.count == 2 else { throw InstallerError.message("Firmware manifest is malformed.") }
            let relative = String(fields[1]).trimmingCharacters(in: .whitespaces)
            guard !relative.hasPrefix("/"), !relative.split(separator: "/").contains("..") else { throw InstallerError.message("Firmware manifest path is unsafe.") }
            let file = tree.appendingPathComponent(relative)
            let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values?.isRegularFile == true, values?.isSymbolicLink == false, try CacheService.sha256(file) == String(fields[0]) else {
                return "Firmware missing or SHA-256 mismatch: \(relative)."
            }
            count += 1
        }
        let boardValues = try board.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard boardValues.isRegularFile == true, boardValues.isSymbolicLink == false, try CacheService.sha256(board) == boardHash else { return "WCN3990 board database SHA-256 mismatch." }
        return "\(count) firmware files and board database verified locally. Physical use remains disabled."
    }
}
