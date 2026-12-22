// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CubePets",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "CubePets", targets: ["CubePets"])
    ],
    targets: [
        .target(
            name: "PetCore",
            resources: [.copy("Resources")]
        ),
        .executableTarget(
            name: "CubePets",
            dependencies: ["PetCore"]
        ),
        .testTarget(
            name: "PetCoreTests",
            dependencies: ["PetCore"]
        )
    ]
)
