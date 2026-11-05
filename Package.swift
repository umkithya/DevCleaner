// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevCleaner",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DevCleaner", targets: ["DevCleaner"])
    ],
    targets: [
        .executableTarget(
            name: "DevCleaner",
            path: "Sources/DevCleaner"
        )
    ]
)
