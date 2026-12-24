// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "pixez_document",
    platforms: [.iOS(.v15), .macOS(.v10_15)],
    products: [.library(name: "pixez-document", targets: ["pixez_document"])],
    targets: [.target(name: "pixez_document")]
)
