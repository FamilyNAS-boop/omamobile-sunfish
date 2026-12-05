// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RavenSunfishInstaller",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "RavenSunfishInstaller", targets: ["RavenSunfishInstaller"])],
    targets: [.executableTarget(
        name: "RavenSunfishInstaller",
        resources: [.copy("Resources/device.sha256")]
    )]
)
