import Foundation

// MARK: - Country packs (read-only, bundled in Resources/packs/*.json)

struct EmergencyNumber: Codable, Hashable {
    var label: String
    var number: String
    var primary: Bool = false
}

struct Phrase: Codable, Hashable {
    var english: String
    var local: String
    var pronunciation: String = ""
}

struct MenuTerm: Codable, Hashable {
    var term: String
    var romanised: String = ""
    var meaning: String
}

struct Driving: Codable, Hashable {
    var side: String
    var speedLimits: String
    var mustCarry: String
    var notes: [String] = []
}

struct CountryPack: Codable, Hashable, Identifiable {
    var id: String { code }
    var code: String
    var name: String
    var defaultCity: String
    var flag: String
    var timeZone: String
    var currency: String
    var currencySymbol: String
    /// Indicative only. Users set their own rate in Money; the app never fetches rates.
    var indicativeRatePerGbp: Double
    var plugs: [String]
    var voltage: Int
    var frequency: String
    var exitCode: String
    var callingCode: String
    var lat: Double
    var lon: Double
    var eu: Bool = false
    var schengen: Bool = false
    var passportMonthsOnArrival: Int = 0
    var emergency: [EmergencyNumber]
    var tipping: [String] = []
    var etiquette: [String] = []
    var avoid: [String] = []
    var water: String = ""
    var scams: [String] = []
    var language: String = ""
    var phrases: [Phrase] = []
    var menu: [MenuTerm] = []
    var driving: Driving
    var idp: String = ""
    var medicines: String = ""
    var entry: [String] = []

    enum CodingKeys: String, CodingKey {
        case code, name, defaultCity, flag, timeZone, currency, currencySymbol, indicativeRatePerGbp, plugs, voltage, frequency, exitCode, callingCode, lat, lon, eu, schengen, passportMonthsOnArrival, emergency, tipping, etiquette, avoid, water, scams, language, phrases, menu, driving, idp, medicines, entry
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        code = try c.decode(String.self, forKey: .code)
        name = try c.decode(String.self, forKey: .name)
        defaultCity = try c.decodeIfPresent(String.self, forKey: .defaultCity) ?? ""
        flag = try c.decodeIfPresent(String.self, forKey: .flag) ?? ""
        timeZone = try c.decode(String.self, forKey: .timeZone)
        currency = try c.decode(String.self, forKey: .currency)
        currencySymbol = try c.decode(String.self, forKey: .currencySymbol)
        indicativeRatePerGbp = try c.decode(Double.self, forKey: .indicativeRatePerGbp)
        plugs = try c.decodeIfPresent([String].self, forKey: .plugs) ?? []
        voltage = try c.decodeIfPresent(Int.self, forKey: .voltage) ?? 230
        frequency = try c.decodeIfPresent(String.self, forKey: .frequency) ?? "50"
        exitCode = try c.decodeIfPresent(String.self, forKey: .exitCode) ?? "00"
        callingCode = try c.decodeIfPresent(String.self, forKey: .callingCode) ?? ""
        lat = try c.decodeIfPresent(Double.self, forKey: .lat) ?? 0
        lon = try c.decodeIfPresent(Double.self, forKey: .lon) ?? 0
        eu = try c.decodeIfPresent(Bool.self, forKey: .eu) ?? false
        schengen = try c.decodeIfPresent(Bool.self, forKey: .schengen) ?? false
        passportMonthsOnArrival = try c.decodeIfPresent(Int.self, forKey: .passportMonthsOnArrival) ?? 0
        emergency = try c.decodeIfPresent([EmergencyNumber].self, forKey: .emergency) ?? []
        tipping = try c.decodeIfPresent([String].self, forKey: .tipping) ?? []
        etiquette = try c.decodeIfPresent([String].self, forKey: .etiquette) ?? []
        avoid = try c.decodeIfPresent([String].self, forKey: .avoid) ?? []
        water = try c.decodeIfPresent(String.self, forKey: .water) ?? ""
        scams = try c.decodeIfPresent([String].self, forKey: .scams) ?? []
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? ""
        phrases = try c.decodeIfPresent([Phrase].self, forKey: .phrases) ?? []
        menu = try c.decodeIfPresent([MenuTerm].self, forKey: .menu) ?? []
        driving = try c.decode(Driving.self, forKey: .driving)
        idp = try c.decodeIfPresent(String.self, forKey: .idp) ?? ""
        medicines = try c.decodeIfPresent(String.self, forKey: .medicines) ?? ""
        entry = try c.decodeIfPresent([String].self, forKey: .entry) ?? []
    }
}

/// Home country. Version 1 supports UK travellers.
enum Home {
    static let name = "United Kingdom"
    static let timeZone = "Europe/London"
    static let callingCode = "44"
    static let currency = "GBP"
    static let symbol = "£"
}

// MARK: - User data (stored only on this device)

struct Stop: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var country: String
    var city: String = ""
    /// ISO dates, yyyy-MM-dd. Empty when not yet known.
    var from: String = ""
    var to: String = ""
}

struct Expense: Codable, Hashable, Identifiable {
    var id: String = UUID().uuidString
    var description: String
    var amount: Double
    var country: String
    var stopId: String
    var category: String = "Other"
    var createdAt: Date = Date()
}

struct Pin: Codable, Hashable {
    var label: String
    var lat: Double
    var lon: Double
    var savedAt: Date
}

enum GlassStyle: String, Codable, CaseIterable, Identifiable {
    case clear = "Clear", tinted = "Tinted"
    var id: String { rawValue }
}

enum Backdrop: String, Codable, CaseIterable, Identifiable {
    case aegean = "Aegean sky", sunset = "Sunset over Chania", olive = "Olive grove", harbour = "Night harbour", photo = "My photo"
    var id: String { rawValue }
}

struct AppState: Codable, Equatable {
    var schemaVersion: Int = 1
    var stops: [Stop] = []
    var activeIndex: Int = 0
    var expenses: [Expense] = []
    /// User-set rates, units of local currency per £1, keyed by currency code.
    var rates: [String: Double] = [:]
    var homeNumber: String = ""
    var readiness: Set<String> = []
    var packTemplate: String = "Beach"
    var packed: [String: Set<Int>] = [:]
    var schengenDaysAlreadyUsed: Int = 0
    var medicalNote: String = ""
    var passportExpiry: String = ""
    var insuranceEnds: String = ""
    var ghicExpiry: String = ""
    /// Outbound flight, ISO date-time yyyy-MM-dd'T'HH:mm, local to the device.
    var flightDeparture: String = ""
    var medsTime: String = "08:00"
    var safeTime: String = "21:00"
    var reminders: [String: Bool] = [:]
    var pin: Pin? = nil
    var onboarded: Bool = false
    var glass: GlassStyle = .clear
    var backdrop: Backdrop = .aegean

    init() {}

    // Tolerant decoding so older backups and Android exports still load.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        schemaVersion = v(.schemaVersion, 1)
        stops = v(.stops, [])
        activeIndex = v(.activeIndex, 0)
        expenses = v(.expenses, [])
        rates = v(.rates, [:])
        homeNumber = v(.homeNumber, "")
        readiness = v(.readiness, [])
        packTemplate = v(.packTemplate, "Beach")
        packed = v(.packed, [:])
        schengenDaysAlreadyUsed = v(.schengenDaysAlreadyUsed, 0)
        medicalNote = v(.medicalNote, "")
        passportExpiry = v(.passportExpiry, "")
        insuranceEnds = v(.insuranceEnds, "")
        ghicExpiry = v(.ghicExpiry, "")
        flightDeparture = v(.flightDeparture, "")
        medsTime = v(.medsTime, "08:00")
        safeTime = v(.safeTime, "21:00")
        reminders = v(.reminders, [:])
        pin = v(.pin, nil as Pin?)
        onboarded = v(.onboarded, false)
        glass = v(.glass, .clear)
        backdrop = v(.backdrop, .aegean)
    }
}

let maxStops = 10
