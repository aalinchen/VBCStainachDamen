// swift-tools-version:5.9
import PackageDescription

// This package only exists to run the unit tests of the pure domain layer (`VBCStainachDamen/Domain`) without the
// iOS simulator: `swift test` on a Mac. The app itself is built from VBCStainachDamen.xcodeproj; the same files are
// compiled there directly. Nothing in Domain/ may import SwiftUI, UIKit or WidgetKit.
let package = Package(
    name: "VolleyPulse",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "VolleyDomain", targets: ["VolleyDomain"])
    ],
    targets: [
        .target(name: "VolleyDomain", path: "VBCStainachDamen/Domain"),
        .testTarget(name: "VolleyDomainTests", dependencies: ["VolleyDomain"], path: "Tests/VolleyDomainTests")
    ]
)
