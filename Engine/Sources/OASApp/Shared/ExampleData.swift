import Foundation
import OASData
import OASModels

/// A small made-up data sheet for a guide in Help, with the choices that fit it. The steps of the guide are written from these
/// choices, so they always match the sheet.
struct ExampleSheet {
    struct Column {
        let name: String
        let meaning: LocalizedStringResource
    }

    let fileName: String
    let story: LocalizedStringResource
    let columns: [Column]
    let rows: [[ExportTable.Value]]
    let family: ModelFamily
    let outcome: String
    var event: String?
    var order: [String] = []
    var base: String?
    var status: String?
    var exposure: String?
    var group: String?
    let predictors: [String]
    var second: [String] = []
    var effects = RandomEffects.none
    /// The variable whose effect differs between groups, or between the units of a panel.
    var differing: String?
    /// Before and after with a comparison group.
    var comparison: (group: String, treated: String, time: String, start: Double, unit: String)?
    /// Dates are written as text, which only a CSV file gives back as dates.
    var hasDates = false

    var table: ExportTable { ExportTable(title: "Data", headers: columns.map(\.name), rows: rows) }
}

/// The same numbers on every Mac, so that the examples in Help always give the same results.
struct ExampleNumbers {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed }

    /// Between 0 and 1, never either (SplitMix64; Steele, Lea & Flood 2014).
    mutating func uniform() -> Double {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return (Double((z ^ (z >> 31)) >> 11) + 0.5) / 9007199254740992
    }

    mutating func uniform(_ low: Double, _ high: Double, digits: Int = 0) -> Double { rounded(low + (high - low) * uniform(), digits) }
    mutating func normal() -> Double { (-2 * log(uniform())).squareRoot() * cos(2 * .pi * uniform()) }
    mutating func exponential() -> Double { -log(uniform()) }
    mutating func logistic() -> Double { let u = uniform(); return log(u / (1 - u)) }
    mutating func chance(_ p: Double) -> Bool { uniform() < p }
    mutating func pick(_ values: [String]) -> String { values[Int(uniform() * Double(values.count))] }

    mutating func poisson(_ mean: Double) -> Double {
        var count = 0.0, time = exponential()
        while time < mean {
            count += 1
            time += exponential()
        }
        return count
    }

    mutating func binomial(_ n: Int, _ p: Double) -> Double { Double((0..<n).count { _ in chance(p) }) }

    /// With the Lindley distribution of mean 1, where θ = √2: an exponential, or the sum of two.
    mutating func lindley() -> Double {
        let theta = 2.0.squareRoot()
        return (chance(theta / (1 + theta)) ? exponential() : exponential() + exponential()) / theta
    }

    func rounded(_ x: Double, _ digits: Int) -> Double {
        let scale = pow(10, Double(digits))
        return (x * scale).rounded() / scale
    }
}

extension ExampleSheet {
    static func example(_ family: ModelFamily) -> ExampleSheet {
        switch family {
        case .linear: houses()
        case .mixed: bloodPressure()
        case .logit, .probit: subscriptions(family)
        case .poisson, .negativeBinomial, .poissonLindley, .negativeBinomialLindley: visits(family)
        case .zeroInflatedPoisson, .zeroInflatedNegativeBinomial: fishing(family)
        case .cmp, .heterogeneousCMP: packing(family)
        case .orderedLogit, .orderedProbit: satisfaction(family)
        case .multinomial, .multinomialProbit: drinks(family)
        case .exponential, .weibull, .logNormal, .logLogistic, .cox: repairs(family)
        }
    }

    private static func name(_ family: ModelFamily) -> String { "Example \(String(localized: family.title))" }
    private static func yes(_ value: Bool) -> ExportTable.Value { .text(value ? "Yes" : "No") }

    private static func houses() -> ExampleSheet {
        var random = ExampleNumbers(11)
        let rows: [[ExportTable.Value]] = (0..<200).map { _ in
            let area = random.uniform(45, 220), age = random.uniform(0, 80), garden = random.chance(0.5), district = random.pick(["Center", "North", "South"])
            let price = 60 + 1.6 * area - 0.7 * age + (garden ? 18 : 0) + (district == "Center" ? 45 : district == "South" ? 12 : 0) + 22 * random.normal()
            return [.number(random.rounded(price, 1)), .number(area), .number(age), yes(garden), .text(district)]
        }
        return ExampleSheet(fileName: name(.linear), story: "Each row is one house that was sold.", columns: [
            .init(name: "price_thousands", meaning: "The price. This is the outcome, a measurement."),
            .init(name: "area_m2", meaning: "The floor area in square meters."),
            .init(name: "age_years", meaning: "The age of the house."),
            .init(name: "garden", meaning: "Yes or No."),
            .init(name: "district", meaning: "One of three districts."),
        ], rows: rows, family: .linear, outcome: "price_thousands", predictors: ["area_m2", "age_years", "garden", "district"])
    }

    static func careHomes() -> ExampleSheet {
        var random = ExampleNumbers(31)
        let years = [0.05, -0.04, 0.10, 0.16, 0.13, 0.26, 0.31, 0.38]
        let rows: [[ExportTable.Value]] = (1...60).flatMap { home -> [[ExportTable.Value]] in
            let isTrained = home.isMultiple(of: 2), residents = random.uniform(30, 110).rounded(), level = -1.5 + 0.25 * random.normal() + (isTrained ? 0.15 : 0)
            return years.indices.map { k in
                let index = level + years[k] + (isTrained && k >= 5 ? -0.36 : 0)
                return [.text("H" + String(format: "%02d", home)), .number(Double(2018 + k)), yes(isTrained), .number(residents), .number(random.poisson(residents * exp(index)))]
            }
        }
        return ExampleSheet(fileName: "Example Before and after with a comparison group", story: "Each row is one year of one care home. Half of the homes trained their staff to prevent falls, all from 2023 on. The other homes never did.", columns: [
            .init(name: "home", meaning: "The name of the home. It has one row for each year."),
            .init(name: "year", meaning: "2018 to 2025. The training started in 2023."),
            .init(name: "training", meaning: "Yes for the homes that got the training at some time, also in their rows from before it. No for the others."),
            .init(name: "residents", meaning: "How many people live in the home."),
            .init(name: "falls", meaning: "How many falls there were in that year. This is the outcome, a count."),
        ], rows: rows, family: .poisson, outcome: "falls", exposure: "residents", predictors: [], comparison: ("training", "Yes", "year", 2023, "home"))
    }

    static func junctions() -> ExampleSheet {
        var random = ExampleNumbers(58)
        let years = [0, 0.05, -0.03, 0.06, 0.08, 0.04, 0.1, 0.12]
        var places = (1...150).map { _ -> (traffic: Double, hasSignals: Bool, level: Double, before: [Double]) in
            let traffic = 9 + 0.5 * random.normal(), hasSignals = random.chance(0.4), level = -5.3 + 0.7 * traffic - (hasSignals ? 0.3 : 0) + 0.5 * random.normal()
            return (traffic, hasSignals, level, [])
        }
        for i in places.indices { places[i].before = years.prefix(4).map { random.poisson(exp(places[i].level + $0)) } }
        func total(_ i: Int) -> Double { places[i].before.reduce(0, +) }
        // Every second one of the 50 highest counts, so that others like them stay as reference.
        let rebuilt = Set(places.indices.sorted { (total($0), $1) > (total($1), $0) }.prefix(50).enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element))
        let rows: [[ExportTable.Value]] = places.indices.flatMap { i -> [[ExportTable.Value]] in
            let place = places[i], isRebuilt = rebuilt.contains(i)
            return years.indices.map { k in
                let crashes = k < 4 ? place.before[k] : random.poisson(exp(place.level + years[k] + (isRebuilt ? -0.25 : 0)))
                return [.text("J" + String(format: "%03d", i + 1)), .number(Double(2017 + k)), yes(isRebuilt), .number((place.traffic * 1000).rounded() / 1000), yes(place.hasSignals), .number(crashes)]
            }
        }
        return ExampleSheet(fileName: "Example Counts before and after", story: "Each row is one year of one road junction. Of the 50 junctions with the most crashes, 25 were rebuilt, all from 2021 on.", columns: [
            .init(name: "junction", meaning: "The name of the junction. It has one row for each year."),
            .init(name: "year", meaning: "2017 to 2024. The rebuilt junctions opened in 2021."),
            .init(name: "rebuilt", meaning: "Yes for the junctions that were rebuilt, also in their rows from before. No for the others."),
            .init(name: "log_traffic", meaning: "The logarithm of the vehicles per day."),
            .init(name: "signals", meaning: "Whether the junction has traffic signals."),
            .init(name: "crashes", meaning: "How many crashes there were in that year."),
        ], rows: rows, family: .negativeBinomial, outcome: "crashes", predictors: ["log_traffic", "signals"], comparison: ("rebuilt", "Yes", "year", 2021, "junction"))
    }

    static func bloodPressure() -> ExampleSheet {
        var random = ExampleNumbers(12)
        let rows: [[ExportTable.Value]] = (1...40).flatMap { patient -> [[ExportTable.Value]] in
            let age = random.uniform(35, 75), treatment = patient.isMultiple(of: 2) ? "New" : "Usual", intercept = 8 * random.normal(), slope = 0.6 * random.normal()
            return (0..<6).map { week in
                let pressure = 112 + 0.5 * age + intercept + (-0.8 + slope) * Double(week) + (treatment == "New" ? -6 : 0) + 4 * random.normal()
                return [.text("P" + String(format: "%02d", patient)), .number(Double(week)), .text(treatment), .number(age), .number(pressure.rounded())]
            }
        }
        return ExampleSheet(fileName: "Example Linear regression with random effects", story: "Each row is one visit. Every patient came six times, so every patient has six rows.", columns: [
            .init(name: "patient", meaning: "Who was measured. This names the groups, and it is the same in all rows of a patient."),
            .init(name: "week", meaning: "The week of the visit. It differs within a patient."),
            .init(name: "treatment", meaning: "New or Usual. It is repeated in every row of a patient."),
            .init(name: "age", meaning: "The patient's age, also repeated."),
            .init(name: "blood_pressure", meaning: "The outcome, a measurement."),
        ], rows: rows, family: .linear, outcome: "blood_pressure", group: "patient", predictors: ["week", "treatment", "age"], effects: .mixed, differing: "week")
    }

    private static func subscriptions(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(13)
        let rows: [[ExportTable.Value]] = (0..<400).map { _ in
            let age = random.uniform(18, 75), visits = random.poisson(4), member = random.chance(0.4), region = random.pick(["East", "North", "West"])
            let index = -1.6 - 0.02 * age + 0.4 * visits + (member ? 0.9 : 0) + (region == "West" ? 0.5 : 0)
            let error = family == .probit ? random.normal() * 1.6 : random.logistic()
            return [yes(index + error > 0), .number(age), .number(visits), yes(member), .text(region)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one customer.", columns: [
            .init(name: "subscribed", meaning: "Yes or No. This is the outcome, with exactly two values. 1 and 0 work too."),
            .init(name: "age", meaning: "The customer's age."),
            .init(name: "visits", meaning: "How often the customer came last month."),
            .init(name: "member", meaning: "Yes or No."),
            .init(name: "region", meaning: "One of three regions."),
        ], rows: rows, family: family, outcome: "subscribed", event: "Yes", predictors: ["age", "visits", "member", "region"])
    }

    private static func visits(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(14)
        let rows: [[ExportTable.Value]] = (0..<500).map { _ in
            let age = random.uniform(20, 80), ill = random.chance(0.3), insurance = random.pick(["Basic", "Plus"]), years = random.uniform(0.5, 3, digits: 1)
            let mean = years * exp(-0.9 + 0.015 * age + (ill ? 0.7 : 0) + (insurance == "Plus" ? 0.25 : 0))
            // How much people differ for reasons that are not in the sheet.
            let factor: Double = switch family {
            case .poisson: 1
            case .negativeBinomial: (random.exponential() + random.exponential()) / 2
            case .poissonLindley: poissonLindleyFactor(mean, &random)
            default: random.lindley() * (random.exponential() + random.exponential()) / 2
            }
            return [.number(random.poisson(mean * factor)), .number(age), yes(ill), .text(insurance), .number(years)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one person who was followed for some time.", columns: [
            .init(name: "doctor_visits", meaning: "How many visits there were: 0, 1, 2 and so on. This is the outcome, a count."),
            .init(name: "age", meaning: "The person's age."),
            .init(name: "chronic_illness", meaning: "Yes or No."),
            .init(name: "insurance", meaning: "Basic or Plus."),
            .init(name: "years_observed", meaning: "How long the person was followed. This is the exposure, always above 0."),
        ], rows: rows, family: family, outcome: "doctor_visits", exposure: "years_observed", predictors: ["age", "chronic_illness", "insurance"])
    }

    /// A Lindley variable of this mean, divided by the mean.
    private static func poissonLindleyFactor(_ mean: Double, _ random: inout ExampleNumbers) -> Double {
        let theta = ((1 - mean) + ((mean - 1) * (mean - 1) + 8 * mean).squareRoot()) / (2 * mean)
        let value = random.chance(theta / (1 + theta)) ? random.exponential() : random.exponential() + random.exponential()
        return value / theta / mean
    }

    private static func fishing(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(15)
        let rows: [[ExportTable.Value]] = (0..<600).map { _ in
            let hours = random.uniform(1, 8, digits: 1), people = random.uniform(1, 5), guide = random.chance(0.35), distance = random.uniform(0, 40)
            let isNever = random.chance(1 / (1 + exp(2.2 - 0.09 * distance)))
            let mean = exp(-0.2 + 0.18 * hours + 0.12 * people + (guide ? 0.5 : 0))
            let factor = family == .zeroInflatedNegativeBinomial ? (random.exponential() + random.exponential()) / 2 : 1
            return [.number(isNever ? 0 : random.poisson(mean * factor)), .number(hours), .number(people), yes(guide), .number(distance)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one group that visited a lake. Some groups caught nothing because they never fished, and the sheet does not say which.", columns: [
            .init(name: "fish_caught", meaning: "0, 1, 2 and so on. This is the outcome, a count with many zeros."),
            .init(name: "hours", meaning: "How long the group stayed."),
            .init(name: "people", meaning: "How many people were in the group."),
            .init(name: "guide", meaning: "Yes or No."),
            .init(name: "distance_km", meaning: "How far from the water the group camped. It may explain who never fished."),
        ], rows: rows, family: family, outcome: "fish_caught", predictors: ["hours", "people", "guide"], second: ["distance_km"])
    }

    private static func packing(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(16)
        let rows: [[ExportTable.Value]] = (0..<300).map { _ in
            let experience = random.uniform(0, 10, digits: 1), training = random.chance(0.5), shift = random.pick(["Day", "Night"])
            let mean = exp(1.1 + 0.05 * experience + (training ? 0.2 : 0))
            // Fewer possible successes for the same mean vary less.
            let isSteady = family == .cmp || shift == "Day"
            let count = isSteady ? random.binomial(12, min(0.95, mean / 12)) : random.poisson(mean)
            return [.number(count), .number(experience), yes(training), .text(shift)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one hour of work.", columns: [
            .init(name: "boxes_packed", meaning: "How many boxes were packed. This is the outcome, a count that varies little."),
            .init(name: "experience_years", meaning: "The worker's experience."),
            .init(name: "training", meaning: "Yes or No."),
            .init(name: "shift", meaning: "Day or Night. Work may be less steady at night."),
        ], rows: rows, family: family, outcome: "boxes_packed", predictors: ["experience_years", "training"] + (family == .cmp ? ["shift"] : []),
           second: family == .cmp ? [] : ["shift"])
    }

    private static func satisfaction(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(17)
        let rows: [[ExportTable.Value]] = (0..<400).map { _ in
            let wait = random.uniform(0, 60), price = random.uniform(5, 40), staff = random.pick(["Friendly", "Neutral"]), online = random.chance(0.5)
            let index = 1.8 - 0.045 * wait - 0.03 * price + (staff == "Friendly" ? 0.9 : 0) + (online ? 0.4 : 0)
            let value = index + (family == .orderedProbit ? 1.6 * random.normal() : random.logistic())
            return [.text(value < -0.7 ? "Low" : value < 1 ? "Medium" : "High"), .number(wait), .number(price), .text(staff), yes(online)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one customer who answered a survey.", columns: [
            .init(name: "satisfaction", meaning: "Low, Medium or High. This is the outcome, with categories in an order."),
            .init(name: "wait_minutes", meaning: "How long the customer waited."),
            .init(name: "price", meaning: "What the customer paid."),
            .init(name: "staff", meaning: "Friendly or Neutral."),
            .init(name: "booked_online", meaning: "Yes or No."),
        ], rows: rows, family: family, outcome: "satisfaction", order: ["Low", "Medium", "High"], predictors: ["wait_minutes", "price", "staff", "booked_online"])
    }

    private static func drinks(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(18)
        let rows: [[ExportTable.Value]] = (0..<500).map { _ in
            let temperature = random.uniform(-2, 34), age = random.uniform(18, 75), time = random.pick(["Afternoon", "Morning"])
            let scores = [("Coffee", 0.9 - 0.03 * temperature + (time == "Morning" ? 0.9 : 0)), ("Juice", -1.2 + 0.06 * temperature - 0.01 * age), ("Tea", -0.6 - 0.02 * temperature + 0.02 * age)]
            // The largest score with extreme-value noise has the probabilities of the model.
            let choice = scores.map { ($0.0, $0.1 - log(random.exponential())) }.max { $0.1 < $1.1 }!.0
            return [.text(choice), .number(temperature), .number(age), .text(time)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one order in a café.", columns: [
            .init(name: "drink", meaning: "Coffee, Juice or Tea. This is the outcome, with categories in no order."),
            .init(name: "temperature", meaning: "The temperature outside."),
            .init(name: "age", meaning: "The customer's age."),
            .init(name: "time_of_day", meaning: "Morning or Afternoon."),
        ], rows: rows, family: family, outcome: "drink", base: "Coffee", predictors: ["temperature", "age", "time_of_day"])
    }

    private static func repairs(_ family: ModelFamily) -> ExampleSheet {
        var random = ExampleNumbers(19)
        let rows: [[ExportTable.Value]] = (0..<300).map { _ in
            let age = random.uniform(0, 20), part = random.pick(["In stock", "Ordered"]), size = random.pick(["Large", "Small"])
            let noise: Double = switch family {
            case .exponential: random.exponential()
            case .logNormal: exp(0.7 * random.normal())
            case .logLogistic: exp(0.45 * random.logistic())
            default: pow(random.exponential(), 1 / 1.6)
            }
            let days = exp(1.3 + 0.03 * age + (part == "Ordered" ? 0.8 : 0) + (size == "Large" ? 0.3 : 0)) * noise, limit = random.uniform(5, 40)
            return [.number(max(0.1, random.rounded(min(days, limit), 1))), yes(days <= limit), .number(age), .text(part), .text(size)]
        }
        return ExampleSheet(fileName: name(family), story: "Each row is one machine that was sent for repair.", columns: [
            .init(name: "days", meaning: "How long the repair lasted, or had lasted when recording stopped. This is the outcome, always above 0."),
            .init(name: "finished", meaning: "Yes if the repair ended, No if it was still running when recording stopped."),
            .init(name: "machine_age", meaning: "The age of the machine."),
            .init(name: "part", meaning: "In stock or Ordered."),
            .init(name: "size", meaning: "Large or Small."),
        ], rows: rows, family: family, outcome: "days", event: "Yes", status: "finished", predictors: ["machine_age", "part", "size"])
    }

    /// Several rows for each clinic, for the guide to random intercepts and slopes.
    static func clinics() -> ExampleSheet {
        var random = ExampleNumbers(21)
        let rows: [[ExportTable.Value]] = (1...30).flatMap { clinic -> [[ExportTable.Value]] in
            let intercept = 0.8 * random.normal(), slope = 0.35 * random.normal()
            return (0..<20).map { _ in
                let sessions = random.uniform(0, 6), age = random.uniform(20, 80)
                let index = 0.2 + intercept + (0.45 + slope) * sessions - 0.025 * age
                return [.text("C" + String(format: "%02d", clinic)), yes(index + random.logistic() > 0), .number(sessions), .number(age)]
            }
        }
        return ExampleSheet(fileName: "Example Random intercept and slopes", story: "Each row is one patient. Every clinic treated 20 patients, so every clinic has 20 rows.", columns: [
            .init(name: "clinic", meaning: "Where the patient was treated. This names the groups."),
            .init(name: "improved", meaning: "Yes or No. This is the outcome."),
            .init(name: "sessions", meaning: "How many sessions the patient had. It differs within a clinic."),
            .init(name: "age", meaning: "The patient's age."),
        ], rows: rows, family: .logit, outcome: "improved", event: "Yes", group: "clinic", predictors: ["sessions", "age"], effects: .mixed, differing: "sessions")
    }

    /// Several rows for each place, for the guide to random intercepts of zero-inflated counts.
    static func feedingPlaces() -> ExampleSheet {
        var random = ExampleNumbers(24)
        let rows: [[ExportTable.Value]] = (1...40).flatMap { place -> [[ExportTable.Value]] in
            let more = 0.5 * random.normal(), disturbed = 1.1 * random.normal()
            return (0..<15).map { _ in
                let temperature = random.uniform(-5, 20), food = random.chance(0.5), noise = random.uniform(30, 80)
                let isEmpty = random.chance(1 / (1 + exp(4.4 - 0.06 * noise - disturbed)))
                let mean = exp(1 + more + 0.03 * temperature + (food ? 0.5 : 0))
                return [.text("F" + String(format: "%02d", place)), .number(isEmpty ? 0 : random.poisson(mean)), .number(temperature), yes(food), .number(noise)]
            }
        }
        return ExampleSheet(fileName: "Example Random effects for zero-inflated counts", story: "Each row is one morning at a feeding place for birds. Every place was watched on 15 mornings, so every place has 15 rows. On some mornings a disturbance kept all birds away, and the sheet does not say when.", columns: [
            .init(name: "place", meaning: "Where the birds were counted. This names the groups."),
            .init(name: "birds", meaning: "0, 1, 2 and so on. This is the outcome, a count with many zeros."),
            .init(name: "temperature", meaning: "The temperature that morning."),
            .init(name: "food", meaning: "Whether food had been put out, Yes or No."),
            .init(name: "noise_db", meaning: "The noise near the place. It may explain the mornings without birds."),
        ], rows: rows, family: .zeroInflatedPoisson, outcome: "birds", group: "place", predictors: ["temperature", "food"], second: ["noise_db"], effects: .mixed)
    }

    /// Several rows for each café, for the guide to random effects of a multinomial logit.
    static func cafes() -> ExampleSheet {
        var random = ExampleNumbers(23)
        let rows: [[ExportTable.Value]] = (1...40).flatMap { cafe -> [[ExportTable.Value]] in
            let first = random.normal(), juice = 0.8 * first, tea = 0.8 * (0.4 * first + 0.9 * random.normal())
            return (0..<20).map { _ in
                let temperature = random.uniform(5, 32, digits: 0), age = random.uniform(18, 75)
                let weights = [1, exp(-2.4 + juice + 0.12 * temperature), exp(-1.2 + tea + 0.02 * age)]
                let u = random.uniform() * weights.reduce(0, +)
                let drink = u < 1 ? "Coffee" : u < 1 + weights[1] ? "Juice" : "Tea"
                return [.text("K" + String(format: "%02d", cafe)), .text(drink), .number(temperature), .number(age)]
            }
        }
        return ExampleSheet(fileName: "Example Random effects of a multinomial logit", story: "Each row is one order. Every café has 20 orders, so every café has 20 rows.", columns: [
            .init(name: "cafe", meaning: "Where the order was made. This names the groups."),
            .init(name: "drink", meaning: "Coffee, Juice or Tea. This is the outcome."),
            .init(name: "temperature", meaning: "The temperature outside. It differs within a café."),
            .init(name: "age", meaning: "The customer's age."),
        ], rows: rows, family: .multinomial, outcome: "drink", base: "Coffee", group: "cafe", predictors: ["temperature", "age"], effects: .mixed)
    }

    /// Several rows for each person, for the guide to random parameters of zero-inflated counts.
    static func gymVisits() -> ExampleSheet {
        var random = ExampleNumbers(25)
        let rows: [[ExportTable.Value]] = (1...120).flatMap { person -> [[ExportTable.Value]] in
            let slope = 0.2 + 0.2 * random.normal()
            return (0..<12).map { _ in
                let reminders = random.uniform(0, 6, digits: 0), rain = random.uniform(0, 7, digits: 0), holiday = random.chance(0.3)
                let isEmpty = random.chance(1 / (1 + exp(holiday ? -0.5 : 1.8)))
                return [.text("M" + String(format: "%03d", person)), .number(isEmpty ? 0 : random.poisson(exp(0.5 + slope * reminders - 0.06 * rain))),
                        .number(reminders), .number(rain), yes(holiday)]
            }
        }
        return ExampleSheet(fileName: "Example Random parameters for zero-inflated counts", story: "Each row is one week of one member of a gym. Every member was followed for 12 weeks, so every member has 12 rows. In some weeks a member was away and could not come at all.", columns: [
            .init(name: "member", meaning: "Who the week belongs to. This is the panel variable."),
            .init(name: "visits", meaning: "0, 1, 2 and so on. This is the outcome, a count with many zeros."),
            .init(name: "reminders", meaning: "How many reminders the member received that week. People may react to them differently."),
            .init(name: "rainy_days", meaning: "The number of rainy days that week."),
            .init(name: "holiday", meaning: "Whether there was a school holiday, Yes or No. It may explain the weeks away."),
        ], rows: rows, family: .zeroInflatedPoisson, outcome: "visits", group: "member", predictors: ["reminders", "rainy_days"], second: ["holiday"], effects: .randomParameters, differing: "reminders")
    }

    /// Several weeks for each household, for the guide to linear regression with random parameters.
    static func households() -> ExampleSheet {
        var random = ExampleNumbers(41)
        let rows: [[ExportTable.Value]] = (1...120).flatMap { household -> [[ExportTable.Value]] in
            let slope = 2 + 0.8 * random.normal(), area = random.uniform(50, 180)
            return (0..<8).map { _ in
                let cold = random.uniform(0, 20), guests = random.chance(0.3)
                let energy = 25 + slope * cold + (guests ? 9 : 0) + 0.25 * area + 6 * random.normal()
                return [.text("H" + String(format: "%03d", household)), .number(cold), yes(guests), .number(area), .number(energy.rounded())]
            }
        }
        return ExampleSheet(fileName: "Example Linear regression with random parameters", story: "Each row is one week of one household. Every household was recorded for eight weeks, so every household has eight rows.", columns: [
            .init(name: "household", meaning: "Which household it was. This is the panel variable."),
            .init(name: "cold_degrees", meaning: "How many degrees colder than 18 °C it was outside that week. Some homes need much more heating than others."),
            .init(name: "guests", meaning: "Yes or No."),
            .init(name: "area_m2", meaning: "The size of the home, repeated in every row."),
            .init(name: "energy_kwh", meaning: "The outcome, a measurement: the energy used in the week."),
        ], rows: rows, family: .linear, outcome: "energy_kwh", group: "household", predictors: ["cold_degrees", "guests", "area_m2"], effects: .randomParameters, differing: "cold_degrees")
    }

    /// Several rows for each person, for the guide to random parameters.
    static func purchases() -> ExampleSheet {
        var random = ExampleNumbers(22)
        let rows: [[ExportTable.Value]] = (1...150).flatMap { person -> [[ExportTable.Value]] in
            let slope = -0.5 + 0.35 * random.normal(), income = random.uniform(20, 90)
            return (0..<8).map { _ in
                let price = random.uniform(1, 10, digits: 1), discount = random.chance(0.4)
                let index = 1.6 + slope * price + (discount ? 0.8 : 0) + 0.015 * income
                return [.text("P" + String(format: "%03d", person)), yes(index + random.logistic() > 0), .number(price), yes(discount), .number(income)]
            }
        }
        return ExampleSheet(fileName: "Example Random parameters", story: "Each row is one offer. Every person saw eight offers, so every person has eight rows.", columns: [
            .init(name: "person", meaning: "Who saw the offer. This is the panel variable."),
            .init(name: "bought", meaning: "Yes or No. This is the outcome."),
            .init(name: "price", meaning: "The price that was offered. People may react to it differently."),
            .init(name: "discount", meaning: "Yes or No."),
            .init(name: "income_thousands", meaning: "The person's income, repeated in every row."),
        ], rows: rows, family: .logit, outcome: "bought", event: "Yes", group: "person", predictors: ["price", "discount", "income_thousands"], effects: .randomParameters, differing: "price")
    }
}

extension ExampleSheet {
    /// The columns as the app reads them from the saved file.
    var data: [DataColumn] {
        get throws { try TextTable.read(TableExport.csv([table], hasTitles: false), name: fileName).columns }
    }

    /// The choices of the guide's steps, as the engine takes them.
    func specification(_ data: [DataColumn]) -> ModelSpecification {
        func id(_ name: String) -> DataColumn.ID { data.first { $0.name == name }!.id }
        func predictor(_ name: String) -> ModelSpecification.Predictor {
            let column = data.first { $0.name == name }!
            return .init(column: column.id, reference: column.kind == .numeric ? nil : column.levels.first)
        }
        var result = ModelSpecification(
            family: family == .linear && effects == .mixed ? .mixed : family, outcome: id(outcome), event: event, order: order, baseOutcome: base, status: status.map(id),
            group: effects == .randomParameters ? nil : group.map(id), exposure: exposure.map(id),
            predictors: predictors.map(predictor), secondPredictors: second.map(predictor))
        result.effects = family == .linear && effects == .mixed ? .none : effects
        if family.isMultinomial, effects == .mixed {
            result.randomCategoryEffects = Set(data[id(outcome)].levels.filter { $0 != base }.map { CategoryCoefficient(variable: nil, category: $0) })
        }
        if let differing {
            if effects == .randomParameters {
                result.panel = group.map(id)
                result.randomCoefficients = [id(differing): .normal]
            } else {
                result.randomSlopes = [id(differing)]
            }
        }
        return result
    }
}

extension ExampleSheet {
    /// A sheet for a hypothesis test, with only the columns that it uses.
    init(test: HypothesisTest) {
        if test.family == .timeSeries { self.init(series: test); return }
        var random = ExampleNumbers(31)
        let doses = ["Low", "Middle", "High"], ratings = ["Good", "Fair", "Poor"]
        let rows: [[String: ExportTable.Value]] = (0..<60).map { i in
            let dose = i % 3, isTreated = i % 2 == 0, clinic = ["North", "South", "West"][(i / 6) % 3], level = random.normal()
            let before = random.rounded(80 + 8 * level + 3 * random.normal(), 1), after = random.rounded(before - 3 - 2 * Double(dose) + 4 * random.normal(), 1)
            let first = ratings[min(2, Int(random.uniform() * 3))], days = random.uniform(5, isTreated ? 90 : 60)
            func week(_ w: Double) -> ExportTable.Value { .number(random.rounded(50 - 2 * w + 5 * level + 3 * random.normal(), 1)) }
            return [
                "person": .text("P" + String(format: "%02d", i + 1)), "treatment": .text(isTreated ? "New" : "Usual"), "dose": .text(doses[dose]), "clinic": .text(clinic),
                "weight_before": .number(before), "weight_after": .number(after), "height": .number(random.rounded(170 + 6 * level + 6 * random.normal(), 1)),
                "week_1": week(1), "week_2": week(2), "week_3": week(3), "visits": .number(random.poisson(isTreated ? 2 : 3)),
                "improved": Self.yes(random.chance(0.35 + 0.15 * Double(dose) + (isTreated ? 0.1 : 0))), "pain_before": Self.yes(random.chance(0.7)), "pain_after": Self.yes(random.chance(0.4)),
                "pain_later": Self.yes(random.chance(0.3)), "rater_1": .text(first), "rater_2": .text(random.chance(0.75) ? first : random.pick(ratings)),
                "days": .number(days), "recovered": Self.yes(random.chance(0.75)),
            ]
        }
        let names = ["person"] + test.exampleColumns
        self.init(fileName: "Example \(String(localized: test.info.title))", story: "Each row is one person in a made-up study of a treatment.",
                  columns: names.map { .init(name: $0, meaning: Self.meaning($0)) }, rows: rows.map { row in names.map { row[$0]! } }, family: .linear, outcome: "", predictors: [])
    }

    private init(series test: HypothesisTest) {
        var random = ExampleNumbers(8), price = 50.0, demand = 0.0, last = 0.0
        let rows: [[String: ExportTable.Value]] = (1...72).map { month in
            price += 0.1 + 1.5 * random.normal()
            let advertising = 20 + 4 * random.normal()
            demand = 0.4 * demand + 1.2 * last + 3 * random.normal()
            last = advertising - 20
            return ["month": .number(Double(month)), "price": .number(random.rounded(price, 2)), "rival_price": .number(random.rounded(5 + 0.9 * price + random.normal(), 2)),
                    "advertising": .number(random.rounded(advertising, 1)), "sales": .number(random.rounded(200 + 0.15 * Double(month) + (month > 40 ? 6 : 0) + demand, 1))]
        }
        let c = test.exampleColumns, names = [c.last!] + c.dropLast()
        self.init(fileName: "Example \(String(localized: test.info.title))", story: "Each row is one month of a made-up shop.",
                  columns: names.map { .init(name: $0, meaning: Self.meaning($0)) }, rows: rows.map { row in names.map { row[$0]! } }, family: .linear, outcome: "", predictors: [])
    }

    private static func meaning(_ name: String) -> LocalizedStringResource {
        switch name {
        case "month": "The number of the month, from 1. It puts the rows in order. A date works as well."
        case "price", "rival_price": "The average price in that month."
        case "advertising": "Money spent on advertising in that month."
        case "sales": "What was sold in that month."
        case "person": "Who the row is about. The test does not use it."
        case "treatment": "The group of the person: New or Usual."
        case "dose": "The group of the person: Low, Middle or High."
        case "clinic": "Where the person was treated."
        case "weight_before", "weight_after": "A measurement in kilograms, before or after the treatment."
        case "height": "A measurement in centimetres."
        case "week_1", "week_2", "week_3": "The same measurement in that week, each week in its own column."
        case "visits": "A count: whole numbers from 0."
        case "improved", "pain_before", "pain_after", "pain_later": "Yes or No."
        case "rater_1", "rater_2": "What that rater said about the person. Both use the same words."
        case "days": "How long the person was followed, above 0."
        default: "Yes if the event happened, and No if the follow-up ended first."
        }
    }
}

extension HypothesisTest {
    /// The columns of the example, in the order in which the screen asks for them.
    var exampleColumns: [String] {
        switch input {
        case .number: ["weight_before"]
        case .series: [[.dickeyFuller, .phillipsPerron, .kpss].contains(self) ? "price" : "sales", "month"]
        case .twoSeries: self == .granger ? ["advertising", "sales", "month"] : ["price", "rival_price", "month"]
        case .count: ["visits"]
        case .category: self == .goodnessOfFit ? ["clinic"] : ["improved"]
        case .twoGroups: self == .twoRates ? ["visits", "treatment"] : ["weight_after", "treatment"]
        case .groups, .orderedGroups: ["weight_after", "dose"]
        case .pairOfNumbers: ["weight_before", "weight_after"]
        case .twoNumbers: ["weight_before", "height"]
        case .controlled: ["weight_before", "weight_after", "height"]
        case .numbers: self == .bartlettSphericity ? ["weight_before", "weight_after", "height"] : ["week_1", "week_2", "week_3"]
        case .yesNoColumns: ["pain_before", "pain_after", "pain_later"]
        case .twoYesNoGroups: ["improved", "treatment"]
        case .yesNoGroups, .orderedYesNoGroups: ["improved", "dose"]
        case .twoCategories: self == .fisherExact ? ["improved", "treatment"] : ["improved", "clinic"]
        case .sameCategories: self == .kappa ? ["rater_1", "rater_2"] : ["pain_before", "pain_after"]
        case .stratified: ["improved", "treatment", "clinic"]
        case .factors: ["weight_after", "treatment", "dose"]
        case .numbersAgainst: ["weight_before", "height"]
        case .numbersTwoGroups: ["weight_after", "height", "treatment"]
        case .numbersGroups: ["weight_after", "height", "dose"]
        case .survival: ["days", "recovered", "treatment"]
        }
    }

    /// The choices of the guide's steps, as the engine takes them.
    func exampleChoice(_ data: [DataColumn]) -> TestChoice {
        let c = exampleColumns.map { name in data.firstIndex { $0.name == name }! }
        var choice = TestChoice(self)
        switch input {
        case .number, .count, .category: choice.variable = c[0]
        case .series: (choice.variable, choice.time) = (c[0], c[1])
        case .twoSeries: (choice.variable, choice.second, choice.time) = (c[0], c[1], c[2])
        case .twoGroups, .groups, .orderedGroups, .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups, .twoCategories: (choice.variable, choice.group) = (c[0], c[1])
        case .pairOfNumbers, .twoNumbers, .sameCategories: (choice.variable, choice.second) = (c[0], c[1])
        case .controlled: (choice.variable, choice.second, choice.columns) = (c[0], c[1], [c[2]])
        case .numbers, .yesNoColumns, .numbersAgainst: choice.columns = c
        case .stratified, .factors: (choice.variable, choice.group, choice.factor) = (c[0], c[1], c[2])
        case .numbersTwoGroups, .numbersGroups: (choice.columns, choice.group) = ([c[0], c[1]], c[2])
        case .survival: (choice.variable, choice.second, choice.group, choice.level) = (c[0], c[1], c[2], "Yes")
        }
        if [.category, .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups, .yesNoColumns].contains(input), self != .goodnessOfFit { choice.level = "Yes" }
        if input == .orderedGroups || input == .orderedYesNoGroups { choice.order = ["Low", "Middle", "High"] }
        choice.reference = exampleReference
        if self == .hotellingOne { choice.references = [c[0]: 78, c[1]: 170] }
        if self == .oneSampleZ { choice.knownDeviation = 9 }
        if self == .twoSampleZ { (choice.knownDeviation, choice.secondDeviation) = (9, 9) }
        if isEquivalence { choice.margin = 5 }
        return choice
    }

    var exampleReference: Double? {
        switch self {
        case .oneSampleZ, .oneSampleT, .oneSampleEquivalence, .signedRank, .signTest: 78
        case .oneVariance: 9
        case .oneRate: 2
        case .oneProportion, .binomial: 0.5
        default: nil
        }
    }
}

extension StudyChoice {
    /// Every choice of an example filled in.
    init(_ sheet: ExampleSheet, _ variables: [Variable]) {
        func id(_ name: String) -> Variable.ID? { variables.first { $0.column.name == name }?.id }
        self.init()
        method = .empiricalBayes
        outcome = id(sheet.outcome)
        predictors = sheet.predictors.compactMap(id)
        for p in predictors where variables[p].column.levels.contains("No") { references[p] = "No" }
        if let c = sheet.comparison { (group, treated, time, start, unit) = (id(c.group), c.treated, id(c.time), c.start, id(c.unit)) }
    }
}
