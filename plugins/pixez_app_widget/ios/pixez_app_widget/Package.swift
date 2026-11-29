// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "pixez_app_widget",
    platforms: [.iOS(.v15)],
    products: [.library(name: "pixez-app-widget", targets: ["pixez_app_widget"])],
    targets: [.target(name: "pixez_app_widget")]
)
