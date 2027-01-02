import Foundation
import OASCore
import OASValidation
import Testing

let dataFolder = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "Validation/data")

/// Compares the engine with the results that R and Python last produced, so that any
/// change that moves a number fails here. Validation/run.sh reruns R and Python.
@Suite struct ReferenceTests {
    @Test(arguments: [Optimizer.Method.newtonRaphson, .bfgs], [true, false])
    func engineMatches(method: Optimizer.Method, usesAccelerate: Bool) throws {
        try compare(.ordinary, method: method, usesAccelerate: usesAccelerate)
    }

    /// BFGS takes minutes here, so only Validation/run.sh repeats this with it. RandomSlopesTests uses it on smaller data.
    @Test(arguments: [true, false])
    func randomSlopesMatch(usesAccelerate: Bool) throws {
        try compare(.randomSlopes, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test(arguments: [true, false])
    func randomParametersMatch(usesAccelerate: Bool) throws {
        try compare(.randomParameters, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test(arguments: [true, false])
    func correlatedParametersMatch(usesAccelerate: Bool) throws {
        try compare(.correlatedParameters, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test(arguments: [true, false])
    func multinomialParametersMatch(usesAccelerate: Bool) throws {
        try compare(.multinomialParameters, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test(arguments: [true, false])
    func multinomialGroupsMatch(usesAccelerate: Bool) throws {
        try compare(.multinomialGroups, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test func zeroInflatedSlopesMatch() throws {
        try compare(.zeroInflatedSlopes, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test func zeroInflatedParametersMatch() throws {
        try compare(.zeroInflatedParameters, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test func zeroInflatedGroupsMatch() throws {
        try compare(.zeroInflatedGroups, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test func multinomialProbitMatches() throws {
        try compare(.multinomialProbit, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test func placedDrawsMatch() throws {
        try compare(.placedDraws, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test(arguments: [Optimizer.Method.newtonRaphson, .bfgs], [true, false])
    func cmpGroupsMatch(method: Optimizer.Method, usesAccelerate: Bool) throws {
        try compare(.cmpGroups, method: method, usesAccelerate: usesAccelerate)
    }

    @Test func cmpSlopesMatch() throws {
        try compare(.cmpSlopes, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test func cmpParametersMatch() throws {
        try compare(.cmpParameters, method: .newtonRaphson, usesAccelerate: true)
    }

    /// The Cox model with a random intercept.
    @Test(arguments: [true, false]) func frailtyMatch(usesAccelerate: Bool) throws {
        try compare(.frailty, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test func lindleyMatch() throws {
        try compare(.lindley, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test func linearParametersMatch() throws {
        try compare(.linearParameters, method: .newtonRaphson, usesAccelerate: true)
    }

    @Test(arguments: [ValidationPart.plots, .distributions, .tests, .series, .seriesModels, .dynamicModels, .volatility, .systems, .structural, .regimes], [true, false])
    func plotsAndTestsMatch(part: ValidationPart, usesAccelerate: Bool) throws {
        try compare(part, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    @Test(arguments: [Optimizer.Method.newtonRaphson, .bfgs], [true, false])
    func interactionsMatch(method: Optimizer.Method, usesAccelerate: Bool) throws {
        try compare(.interactions, method: method, usesAccelerate: usesAccelerate)
    }

    @Test(arguments: [ValidationPart.interrupted, .beforeAfter, .countStudies], [true, false])
    func beforeAndAfterMatch(part: ValidationPart, usesAccelerate: Bool) throws {
        try compare(part, method: .newtonRaphson, usesAccelerate: usesAccelerate)
    }

    private func compare(_ part: ValidationPart, method: Optimizer.Method, usesAccelerate: Bool) throws {
        let backend: any LinearAlgebraBackend = usesAccelerate ? LinearAlgebra.defaultBackend : PureSwiftBackend()
        let results = try validationReport(part, dataFolder: dataFolder, method: method, backend: backend)
        for reference in part == .ordinary ? ["r.csv", "python.csv"] : part == .randomSlopes ? ["r_slopes.csv", "python_slopes.csv"]
            : part == .plots ? ["r_plots.csv", "python_plots.csv"] : part == .tests ? ["r_tests.csv", "python_tests.csv"]
            : part == .interactions ? ["r_interactions.csv", "python_interactions.csv"]
            : part == .interrupted ? ["r_interrupted.csv", "python_interrupted.csv"]
            : part == .beforeAfter ? ["r_before_after.csv", "python_before_after.csv"]
            : part == .countStudies ? ["r_count_studies.csv", "python_count_studies.csv"]
            : part == .distributions ? ["r_distributions.csv", "python_distributions.csv"]
            : part == .series ? ["r_series.csv", "python_series.csv"]
            : part == .dynamicModels ? ["r_dynamic_models.csv", "python_dynamic_models.csv"]
            : part == .volatility ? ["r_volatility.csv", "python_volatility.csv"] : part == .systems ? ["r_systems.csv", "python_systems.csv"]
            : part == .structural ? ["r_structural.csv", "python_structural.csv"] : part == .regimes ? ["r_regimes.csv", "python_regimes.csv"]
            : part == .seriesModels ? ["r_series_models.csv", "python_series_models.csv"]
            : part == .placedDraws ? ["r_placed.csv", "python_placed.csv"]
            : part == .multinomialGroups ? ["r_multinomial_groups.csv", "python_multinomial_groups.csv"]
            : part == .zeroInflatedParameters ? ["r_zero_inflated_parameters.csv", "python_zero_inflated_parameters.csv"]
            : part == .zeroInflatedSlopes ? ["r_zero_inflated_slopes.csv", "python_zero_inflated_slopes.csv"]
            : part == .zeroInflatedGroups ? ["r_zero_inflated_groups.csv", "python_zero_inflated_groups.csv"]
            : part == .cmpSlopes ? ["r_cmp_slopes.csv", "python_cmp_slopes.csv"]
            : part == .cmpParameters ? ["r_cmp_parameters.csv", "python_cmp_parameters.csv"]
            : part == .frailty ? ["r_frailty.csv", "python_frailty.csv"]
            : part == .lindley ? ["r_lindley.csv", "python_lindley.csv"]
            : part == .linearParameters ? ["r_linear_parameters.csv", "python_linear_parameters.csv"]
            : part == .cmpGroups ? ["r_cmp_groups.csv", "python_cmp_groups.csv"]
            : part == .multinomialProbit ? ["r_multinomial_probit.csv", "python_multinomial_probit.csv"]
            : part == .multinomialParameters ? ["r_multinomial.csv", "python_multinomial.csv"]
            : part == .correlatedParameters ? ["r_correlated.csv", "python_correlated.csv"] : ["r_random.csv", "python_random.csv"] {
            let file = dataFolder.appending(path: "../reference/\(reference)")
            var expected: [String: Double] = [:]
            for line in try String(contentsOf: file, encoding: .utf8).split(whereSeparator: \.isNewline) {
                let comma = try #require(line.lastIndex(of: ","))
                expected[String(line[..<comma])] = Double(line[line.index(after: comma)...])
            }
            #expect(Set(results.map(\.key)) == Set(expected.keys))
            for (key, value) in results {
                let target = try #require(expected[key])
                // The same rule as Validation/compare.py.
                let size = max(abs(value), abs(target)), difference = abs(value - target)
                let error = size == 0 ? 0 : size > 1 || (size < 1e-3 && !key.contains("[cor ")) ? difference / size : difference
                #expect(error <= 1e-6, "\(key): \(value) but \(reference) has \(target)")
            }
        }
    }
}
