import SwiftUI
import UniformTypeIdentifiers

/// The app's icon and name, at the top of the sidebar.
struct AppHeader: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable().scaledToFit().frame(width: 38, height: 38)
                .accessibilityHidden(true)
            Text("Open Analysis Studio").font(.headline).lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }
}

/// Opens the About window from the bottom of the sidebar.
struct AboutButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button { openWindow(id: AboutWindow.id) } label: {
            Label("About", systemImage: "info.circle").contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .help("Version, developer, license and citation")
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}

struct ContentView: View {
    @Bindable var model: AppModel
    @Binding var help: HelpState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            List(Step.allCases, selection: $model.step) { step in
                Label { Text(step.title) } icon: { Image(systemName: step.symbol) }
                    .badge(step == .fitted ? model.fitted.count : 0)
            }
            .safeAreaInset(edge: .top, spacing: 0) { AppHeader() }
            .safeAreaInset(edge: .bottom, spacing: 0) { AboutButton() }
            .navigationSplitViewColumnWidth(min: 200, ideal: 210, max: 260)
        } detail: {
            VStack(spacing: 0) {
                if model.file?.isExample == true { ExampleBanner(model: model, help: $help) }
                Group {
                    switch model.step ?? .data {
                    case .data: DataScreen(model: model)
                    case .types: DataTypesScreen(model: model)
                    case .statistics: StatisticsScreen(model: model)
                    case .distributions: DistributionScreen(model: model)
                    case .tests: TestScreen(model: model, help: $help)
                    case .beforeAfter: CountStudyScreen(model: model)
                    case .visualize: VisualizeScreen(model: model)
                    case .model: ModelScreen(model: model, help: $help)
                    case .results: ResultsScreen(model: model)
                    case .fitted: FittedModelsScreen(model: model)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Other data start the screens afresh.
                .id(model.file?.id)
                .environment(\.isExampleData, model.file?.isExample == true)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Help", systemImage: "questionmark.circle") {
                    let isSeries = model.step == .model ? model.series.kind != nil : model.step == .results && (model.seriesReport != nil || model.seriesComparison != nil)
                    help.show(isSeries ? .series : (model.step ?? .data).helpTopic)
                    openWindow(id: HelpWindow.id)
                }
                .help("Open Help for this screen")
            }
        }
        .fileImporter(isPresented: $model.isChoosingFile, allowedContentTypes: [.xlsx, .commaSeparatedText, .tabSeparatedText, .plainText, .savedModels]) { result in
            switch result {
            case .success(let url): model.open(url)
            case .failure(let error): model.errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog("Remove the data?", isPresented: $model.isConfirmingRemoval) {
            Button("Remove Data", role: .destructive, action: model.removeData)
        } message: {
            Text("The model and its results are cleared too. The file on your Mac is not changed.")
        }
        .confirmationDialog("Open the example in place of your data?", isPresented: Binding($model.pendingExample), presenting: model.pendingExample) { example in
            if !model.fitted.isEmpty { Button("Save Fitted Models First…") { model.saveModels(thenOpen: example) } }
            Button("Open Example") { model.openExample(example) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(model.fitted.isEmpty ? "Your data and choices are cleared from the app. The file on your Mac is not changed."
                 : "Your data, choices and fitted models are cleared from the app. The file on your Mac is not changed.")
        }
        .alert("The file could not be opened", isPresented: Binding($model.errorMessage)) {
        } message: {
            Text(model.errorMessage ?? "")
        }
        .alert("The models could not be saved", isPresented: Binding($model.saveError)) {
        } message: {
            Text(model.saveError ?? "")
        }
    }
}

extension UTType {
    static let xlsx = UTType("org.openxmlformats.spreadsheetml.sheet") ?? .spreadsheet
    static let savedModels = UTType(exportedAs: "org.openanalysisstudio.models")
}

extension Binding where Value == Bool {
    /// True while the optional has a value; setting false clears it.
    init<Wrapped: Sendable>(_ optional: Binding<Wrapped?>) {
        self.init(get: { optional.wrappedValue != nil },
                  set: { if !$0 { optional.wrappedValue = nil } })
    }
}
