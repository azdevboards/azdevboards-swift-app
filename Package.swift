// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AzureDevOpsBoards",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(
            name: "AzureDevOpsBoards",
            targets: ["AzureDevOpsBoards"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/gonzalezreal/swift-markdown-ui", from: "2.3.0")
    ],
    targets: [
        .executableTarget(
            name: "AzureDevOpsBoards",
            dependencies: [
                .product(name: "MarkdownUI", package: "swift-markdown-ui")
            ]
        ),
        .testTarget(
            name: "AzureDevOpsBoardsTests",
            dependencies: ["AzureDevOpsBoards"]
        )
    ]
)
