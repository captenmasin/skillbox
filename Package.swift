// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SkillsManager",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SkillsManager", targets: ["SkillsManager"])
    ],
    targets: [
        .executableTarget(
            name: "SkillsManager",
            path: "Sources/SkillsManager"
        )
    ]
)
