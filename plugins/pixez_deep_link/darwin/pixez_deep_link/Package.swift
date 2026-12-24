// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "pixez_deep_link",
    platforms: [.iOS(.v15), .macOS(.v10_15)],
    products: [.library(name: "pixez-deep-link", targets: ["pixez_deep_link"])],
    targets: [.target(name: "pixez_deep_link")]
)
