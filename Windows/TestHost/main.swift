// Loads a test DLL, then runs the tests in it. `swift test` of Swift 6.4 for Windows leaves the DLL out of its own program in release builds,
// and then reports success without running anything. Used by ../test-engine.ps1.
import Testing
import WinSDK
import Foundation
guard let path = ProcessInfo.processInfo.environment["OAS_TEST_DLL"], path.replacing("/", with: "\\").withCString(encodedAs: UTF16.self, { LoadLibraryW($0) }) != nil else {
    print("cannot load the test DLL, error \(GetLastError())"); exit(2)
}
await __swiftPMEntryPoint() as Never
