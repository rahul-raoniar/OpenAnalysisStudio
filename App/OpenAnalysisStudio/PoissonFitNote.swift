import OASModels
import SwiftUI

struct PoissonFitNote: View {
    let model: AppModel
    let result: ModelResult
    let problem: PoissonFit

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: problem.title).fontWeight(.semibold)
                Text(verbatim: problem.text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                if model.isFitting {
                    FittingView(model: model)
                    Button("Stop", action: model.stopFitting)
                } else {
                    Button(problem.ratio > 1 ? "Fit Negative Binomial Instead" : "Fit CMP Instead") { model.refit(result, as: problem.alternative) }
                        .help("Fits the same variables to the same rows. This model stays in Fitted Models, so you can compare the two.")
                    if let error = model.fitError { Text(error).foregroundStyle(.orange) }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.1), in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.orange.opacity(0.45)) }
    }
}
