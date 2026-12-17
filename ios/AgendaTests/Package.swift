// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "AgendaTests",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "Agenda", path: "Sources/Agenda"),
    .testTarget(name: "AgendaTests", dependencies: ["Agenda"], path: "Tests/AgendaTests"),
  ]
)
