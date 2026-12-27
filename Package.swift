// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "easing",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [.library(name: "Easing", targets: ["Easing"])],
    dependencies: [
        .package(url: "https://github.com/rule-codes/bezier", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/exponential", branch: "main"),
        .package(url: "https://github.com/rule-codes/interval", branch: "main"),
        .package(url: "https://github.com/rule-codes/point", branch: "main"),
        .package(url: "https://github.com/rule-codes/spring", branch: "main"),
        .package(url: "https://github.com/rule-codes/trigonometry", branch: "main"),
    ],
    targets: [
        .target(
            name: "Easing",
            dependencies: [
                .product(name: "Bezier", package: "bezier"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Exponential", package: "exponential"),
                .product(name: "Interval", package: "interval"),
                .product(name: "Point", package: "point"),
                .product(name: "Spring", package: "spring"),
                .product(name: "Trigonometry", package: "trigonometry"),
            ]
        ),
        .testTarget(
            name: "Easing Tests",
            dependencies: [
                .target(name: "Easing")
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
