import SwiftUI

/// What the app is for, who made it and under which license.
struct AboutWindow: View {
    static let id = "about"

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
                    .accessibilityHidden(true)
                Text("Open Analysis Studio").font(.title.weight(.semibold))
                Text("Version \(Self.version) (build \(Self.info("CFBundleVersion")))")
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(AboutText.purpose)
                Text(AboutText.story)
            }
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 8) {
                AboutRow(title: "Developer") { Text(verbatim: AboutText.developer) }
                AboutRow(title: "License") {
                    Text(AboutText.license)
                }
                AboutRow(title: "Citation") {
                    Text(AboutText.citation(Self.version))
                }
                AboutRow(title: "Links") {
                    HStack(spacing: 14) {
                        Link("Website", destination: AboutText.website)
                        Link("Source code", destination: AboutText.sourceCode)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(.background.secondary, in: .rect(cornerRadius: 12))
            Text(AboutText.copyright).font(.subheadline).foregroundStyle(.secondary)
        }
        .textSelection(.enabled)
        .padding(28)
        .frame(width: 480)
    }

    private static var version: String { info("CFBundleShortVersionString") }
    private static func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "–" }
}

private struct AboutRow<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        GridRow {
            Text(title).foregroundStyle(.secondary)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Takes the place of the standard item in the app menu.
struct AboutCommand: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About Open Analysis Studio") { openWindow(id: AboutWindow.id) }
    }
}
