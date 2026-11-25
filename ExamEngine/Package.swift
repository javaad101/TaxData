// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ExamEngine",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "ExamKernel", targets: ["ExamKernel"]),
        .executable(name: "exam-cli", targets: ["ExamCLI"])
    ],
    targets: [
        .target(
            name: "ExamKernel",
            path: "Sources/ExamKernel"
        ),
        .executableTarget(
            name: "ExamCLI",
            dependencies: ["ExamKernel"],
            path: "Sources/ExamCLI"
        ),
        .testTarget(
            name: "ExamKernelTests",
            dependencies: ["ExamKernel"],
            path: "Tests/ExamKernelTests"
        )
    ]
)
