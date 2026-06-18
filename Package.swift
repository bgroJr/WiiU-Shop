// swift-tools-version: 5.10

import PackageDescription

let package = Package(
  name: "wiiu-shop",
  platforms: [
    .macOS(.v14)
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.7.0"),
    .package(url: "https://github.com/apple/swift-log.git", from: "1.6.4"),
    .package(url: "https://github.com/krzyzanowskim/CryptoSwift.git", from: "1.10.0")
  ],
  targets: [
    .executableTarget(
      name: "wiiu-shop",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Logging", package: "swift-log"),
        .product(name: "CryptoSwift", package: "CryptoSwift")
      ]
    ),
  ]
)

