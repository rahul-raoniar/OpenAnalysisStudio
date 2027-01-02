import OASData
import OASModels
import SwiftUI

extension EnvironmentValues {
    /// The open data come from an example, and saved plots have to say so.
    @Entry var isExampleData = false
}

/// Shown above every screen while example data are open.
struct ExampleBanner: View {
    let model: AppModel
    @Binding var help: HelpState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 12) {
            Label { Text(Example.warning).fontWeight(.medium) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                // A text that may wrap is also measured one word per line, and that height pushes the window's content out of place.
                .lineLimit(1)
            Spacer(minLength: 8)
            if let example = model.file?.example {
                Button("Show Guide", systemImage: "book") {
                    help.show(example.page)
                    openWindow(id: HelpWindow.id)
                }
                .help("Open the guide of this example in Help")
            }
            Button("Close Example", systemImage: "xmark", action: model.removeData)
                .help("Clear the example, to open your own data")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(.orange.opacity(0.14))
        .background(.background)
        .overlay(alignment: .bottom) { Rectangle().fill(.orange.opacity(0.5)).frame(height: 1) }
    }
}

/// Opens the example of a guide in the main window.
struct TryExampleBox: View {
    let example: Example
    @Environment(AppModel.self) private var model: AppModel?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Try it now").font(.headline)
                Text(description).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Try This Example", systemImage: "play.fill") {
                openWindow(id: "main")
                model?.tryExample(example)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .fixedSize()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.tint.opacity(0.09), in: .rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.tint.opacity(0.3)) }
    }

    private var description: LocalizedStringResource {
        switch example {
        case .model: "Opens the made-up data below in the main window, with the model and all its choices filled in. Look at the choices, and click **Fit Model**."
        case .study: "Opens made-up data in the main window: 150 junctions, of which 25 with many crashes were rebuilt. Every choice is filled in, and the result appears at once."
        case .test: "Opens the made-up data below in the main window, with the test and all its choices filled in. The result appears at once."
        case .series: "Opens the made-up data below in the main window, with the model and all its choices filled in. Click **Fit Model** to see the results."
        case .plot: "Opens the made-up data below in the main window and draws the plot. Then change the choices and see what they do."
        }
    }
}
