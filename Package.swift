// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "gputop",
  platforms: [.macOS(.v14)],
  targets: [
    .executableTarget(name: "gputop", dependencies: ["GPUTopKit"]),
    .target(name: "GPUTopKit", dependencies: ["CPrivateAPIs"]),
    .target(name: "CPrivateAPIs", linkerSettings: [.linkedLibrary("IOReport")]),
    .testTarget(name: "GPUTopKitTests", dependencies: ["GPUTopKit"]),
  ]
)
