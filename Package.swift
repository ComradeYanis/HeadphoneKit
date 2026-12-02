// swift-tools-version: 5.10
import PackageDescription

var products: [Product] = [.library(name: "RoutingPolicy", targets: ["RoutingPolicy"])]
var targets: [Target] = [
    .target(name: "RoutingPolicy"),
    .target(name: "SonyControl", linkerSettings: [.linkedFramework("IOBluetooth", .when(platforms: [.macOS]))]),
    .testTarget(name: "RoutingPolicyTests", dependencies: ["RoutingPolicy"]),
    .testTarget(name: "SonyControlTests", dependencies: ["SonyControl"])
]

#if os(macOS)
products.append(.executable(name: "HeadphoneKit", targets: ["HeadphoneKit"]))
targets += [
    .target(name: "MacAudio", linkerSettings: [.linkedFramework("CoreAudio")]),
    .executableTarget(name: "HeadphoneKit", dependencies: ["RoutingPolicy", "MacAudio", "SonyControl"])
]
#endif

let package = Package(
    name: "HeadphoneKit",
    platforms: [.macOS("15.0")],
    products: products,
    targets: targets
)
