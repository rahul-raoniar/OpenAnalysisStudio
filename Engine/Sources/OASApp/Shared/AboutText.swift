import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

/// What the About window of both apps says.
enum AboutText {
    static let purpose: LocalizedStringResource = "A free, open-source app that brings statistical models together in one place, for any field of research."
    static let story: LocalizedStringResource = "I am a transportation researcher. The models used in transportation research are spread over many packages, and each wants the data in its own format. The app started from curiosity about whether they could all work in one place, and the fast development of AI tools made it possible. Here you open one Excel or CSV file and fit any of them, with results checked against independent calculations."
    static let developer = "Rahul Raoniar"
    static let license: LocalizedStringResource = "MIT License. Free to use, change and share, as long as the copyright notice is kept."
    static let copyright: LocalizedStringResource = "© 2026 Rahul Raoniar. Provided without warranty of any kind."
    static let website = URL(string: "https://www.rahulraoniar.com/software/open-analysis-studio/")!
    static let sourceCode = URL(string: "https://github.com/rahul-raoniar/Open-Analysis-Studio")!

    static func citation(_ version: String) -> LocalizedStringResource {
        "Raoniar, R. (2027). *Open Analysis Studio* (version \(version)) [Computer software]. \(sourceCode.absoluteString)"
    }
}
