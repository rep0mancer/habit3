// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HabitCore",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v18),
        .watchOS(.v11)
    ],
    products: [
        .library(name: "HabitCore", targets: ["HabitCore"])
    ],
    targets: [
        .target(
            name: "HabitCore",
            path: "Sources/HabitCore"
        )
    ]
)
