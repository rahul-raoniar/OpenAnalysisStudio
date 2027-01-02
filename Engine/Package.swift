// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpenAnalysisEngine",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "OASCore", targets: ["OASCore"]),
        .library(name: "OASData", targets: ["OASData"]),
        .library(name: "OASModels", targets: ["OASModels", "OASDistributions"]),
        // The DLL of the Windows app.
        .library(name: "OASBridge", type: .dynamic, targets: ["OASApp"]),
        .executable(name: "oas-validate", targets: ["oas-validate"]),
    ],
    targets: [
        // The only target that touches Accelerate. A C shim lets us select Apple's
        // current LAPACK interface without unsafe compiler flags.
        .target(
            name: "CAccelerateShim",
            cSettings: [.define("ACCELERATE_NEW_LAPACK")],
            linkerSettings: [.linkedFramework("Accelerate", .when(platforms: [.macOS, .iOS]))]
        ),
        .target(name: "OASCore", dependencies: ["CAccelerateShim"]),
        .target(name: "OASData"),
        .target(name: "OASModels", dependencies: ["OASCore", "OASData"]),
        // Distributions of one variable. A module of its own, because its operators would slow down the compiler in all the others.
        .target(name: "OASDistributions", dependencies: ["OASCore"]),
        // The rules of the app without its screens. The Mac app compiles the folder Shared itself; the Windows app uses this target.
        .target(name: "OASApp", dependencies: ["OASCore", "OASData", "OASModels", "OASDistributions"]),
        // The quantities compared with R and Python, shared by the tests and oas-validate.
        .target(name: "OASValidation", dependencies: ["OASCore", "OASData", "OASModels", "OASDistributions"]),
        .executableTarget(name: "oas-validate", dependencies: ["OASCore", "OASValidation"]),
        // Simulation studies, and single fits for comparison with other programs' packages.
        .executableTarget(name: "oas-study", dependencies: ["OASCore", "OASData", "OASModels", "OASDistributions"]),
        .testTarget(name: "OASCoreTests", dependencies: ["OASCore"]),
        .testTarget(name: "OASDataTests", dependencies: ["OASData"]),
        .testTarget(name: "OASDistributionsTests", dependencies: ["OASDistributions", "OASData"]),
        .testTarget(name: "OASAppTests", dependencies: ["OASApp", "OASData", "OASModels"]),
        .testTarget(name: "OASModelsTests", dependencies: ["OASModels", "OASValidation"]),
    ]
)
