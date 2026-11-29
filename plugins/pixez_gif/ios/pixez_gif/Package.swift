// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "pixez_gif",
    platforms: [.iOS(.v15)],
    products: [.library(name: "pixez-gif", targets: ["pixez_gif"])],
    targets: [.target(name: "pixez_gif")]
)
