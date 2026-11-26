import Foundation

/// Pure functions with no UI dependencies, ported from the Android app.
enum TripLogic {
    static var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private static let iso: DateFormatter = {
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone
        f.locale = Locale(identifier: "en_GB_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    private static let short: DateFormatter = {
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone
        f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM"
        return f
    }()
    private static let long: DateFormatter = {
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone
        f.locale = Locale(identifier: "en_GB"); f.dateFormat = "d MMM yyyy"
        return f
    }()

    static func date(_ s: String) -> Date? { s.isEmpty ? nil : iso.date(from: s) }
    static func isoString(_ d: Date) -> String { iso.string(from: d) }
    static func pretty(_ s: String) -> String { date(s).map { short.string(from: $0) } ?? "Set date" }
    static func prettyLong(_ d: Date) -> String { long.string(from: d) }
    static func addDays(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: d)! }
    static func addMonths(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .month, value: n, to: d)! }
    static func days(_ a: Date, _ b: Date) -> Int { cal.dateComponents([.day], from: a, to: b).day ?? 0 }

    /// Today as a UTC midnight date, matching how trip dates are stored.
    static func today(now: Date = Date()) -> Date {
        let local = Calendar.current.dateComponents([.year, .month, .day], from: now)
        return cal.date(from: local)!
    }

    static func nights(_ s: Stop) -> Int {
        guard let f = date(s.from), let t = date(s.to) else { return 0 }
        return max(0, days(f, t))
    }

    static func tripStart(_ stops: [Stop]) -> Date? { stops.compactMap { date($0.from) }.min() }
    static func tripEnd(_ stops: [Stop]) -> Date? { stops.compactMap { date($0.to) }.max() }

    /// Index of the stop you are in on `day`, or nil.
    static func stopForDate(_ stops: [Stop], _ day: Date) -> Int? {
        for (i, s) in stops.enumerated() {
            if let f = date(s.from), let t = date(s.to), day >= f, day < t { return i }
        }
        return stops.firstIndex { date($0.to) == day }
    }

    /// Change one stop's dates. With `shiftLater`, every later stop moves by the same number
    /// of days as the leave date changed ("extend my stay").
    static func updateStopDates(_ stops: [Stop], index: Int, from: String, to: String, shiftLater: Bool) -> [Stop] {
        let old = stops[index]
        var delta = 0
        if let a = date(old.to), let b = date(to) { delta = days(a, b) }
        return stops.enumerated().map { i, s in
            var s = s
            if i == index { s.from = from; s.to = to }
            else if i > index && shiftLater && delta != 0 {
                if let f = date(s.from) { s.from = isoString(addDays(f, delta)) }
                if let t = date(s.to) { s.to = isoString(addDays(t, delta)) }
            }
            return s
        }
    }

    /// Warnings about gaps and overlaps between consecutive stops.
    static func routeWarnings(_ stops: [Stop]) -> [Int: String] {
        var out: [Int: String] = [:]
        guard stops.count > 1 else { return out }
        for i in 0..<(stops.count - 1) {
            guard let t = date(stops[i].to), let nf = date(stops[i + 1].from) else { continue }
            let gap = days(t, nf)
            if gap < 0 { out[i] = "Overlaps the next stop by \(-gap) day(s)" }
            else if gap > 1 { out[i] = "\(gap - 1) unplanned night(s) before the next stop" }
        }
        return out
    }

    /// Highest number of days in the Schengen area in any rolling 180-day window,
    /// counting arrival and departure days. `alreadyUsed` covers earlier trips.
    static func schengenMaxDays(_ stops: [Stop], alreadyUsed: Int) -> Int {
        var set = Set<Date>()
        for s in stops where Packs.all[s.country]?.schengen == true {
            guard var d = date(s.from), let t = date(s.to) else { continue }
            while d <= t { set.insert(d); d = addDays(d, 1) }
        }
        if set.isEmpty { return 0 }
        let list = set.sorted()
        let best = list.map { day -> Int in
            let lo = addDays(day, -179)
            return list.filter { $0 >= lo && $0 <= day }.count
        }.max() ?? 0
        return best + alreadyUsed
    }

    static func hasSchengen(_ stops: [Stop]) -> Bool { stops.contains { Packs.all[$0.country]?.schengen == true } }

    static func tripCountries(_ stops: [Stop]) -> [String] {
        var seen: [String] = []
        for s in stops where !seen.contains(s.country) { seen.append(s.country) }
        return seen
    }

    static func tripPlugs(_ stops: [Stop]) -> [String] {
        Array(Set(stops.flatMap { Packs.all[$0.country]?.plugs ?? [] })).sorted()
    }

    // MARK: Calling home

    struct Dial { let international: String; let fromHere: String; let tel: String }

    static func ukDial(_ raw: String, exitCode: String) -> Dial? {
        let cleaned = raw.filter { $0.isNumber || $0 == "+" }
        guard cleaned.contains(where: { $0.isNumber }) else { return nil }
        var national = cleaned
        for p in ["+44", "0044", "0"] where national.hasPrefix(p) { national.removeFirst(p.count); break }
        let chars = Array(national)
        let pretty = chars.count >= 10 ? "\(String(chars[0..<4])) \(String(chars[4..<7])) \(String(chars[7...]))" : national
        return Dial(international: "+44 \(pretty)", fromHere: "\(exitCode) 44 \(national)", tel: "tel:+44\(national)")
    }

    enum CallTime { case good, borderline, late }

    static func callTime(now: Date = Date()) -> CallTime {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: Home.timeZone)!
        let h = c.component(.hour, from: now)
        if (9...20).contains(h) { return .good }
        if (7...22).contains(h) { return .borderline }
        return .late
    }

    /// Hours the destination is ahead of the UK right now (may be negative or .5).
    static func hoursVsUk(_ zone: String, now: Date = Date()) -> Double {
        let a = TimeZone(identifier: zone)?.secondsFromGMT(for: now) ?? 0
        let b = TimeZone(identifier: Home.timeZone)?.secondsFromGMT(for: now) ?? 0
        return Double(a - b) / 3600
    }

    static func hoursLabel(_ h: Double) -> String {
        if h == 0 { return "Same time as UK" }
        let v = h == h.rounded() ? String(Int(abs(h))) : String(format: "%.1f", abs(h))
        return h > 0 ? "+\(v)h vs UK" : "−\(v)h vs UK"
    }

    // MARK: Money

    static func money(_ amount: Double, symbol: String, currency: String) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.numberStyle = .decimal
        let dp = currency == "JPY" ? 0 : 2
        f.minimumFractionDigits = dp; f.maximumFractionDigits = dp
        return symbol + (f.string(from: NSNumber(value: amount)) ?? String(amount))
    }

    // MARK: Location

    static func distanceMetres(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 6_371_000.0, rad = Double.pi / 180
        let p1 = lat1 * rad, p2 = lat2 * rad, dp = (lat2 - lat1) * rad, dl = (lon2 - lon1) * rad
        let a = pow(sin(dp / 2), 2) + cos(p1) * cos(p2) * pow(sin(dl / 2), 2)
        return 2 * r * asin(sqrt(a))
    }

    static func bearingDegrees(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let rad = Double.pi / 180
        let p1 = lat1 * rad, p2 = lat2 * rad, dl = (lon2 - lon1) * rad
        let y = sin(dl) * cos(p2)
        let x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        return (atan2(y, x) / rad + 360).truncatingRemainder(dividingBy: 360)
    }

    static func compassPoint(_ deg: Double) -> String {
        ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Int((deg / 45).rounded()) % 8]
    }

    static func distanceLabel(_ m: Double) -> String { m >= 1000 ? String(format: "%.2f km", m / 1000) : "\(Int(m.rounded())) m" }

    /// Sunrise and sunset for a place and date, calculated on the device. Nil in polar day/night.
    static func sunTimes(lat: Double, lon: Double, day: Date) -> (rise: Date, set: Date)? {
        let rad = Double.pi / 180
        let epochDay = floor(day.timeIntervalSince1970 / 86400)
        let jd = epochDay + 0.5 + 2440587.5
        let n = floor(jd - 2451545.0 + 0.0008)
        let jStar = n - lon / 360
        let m = (357.5291 + 0.98560028 * jStar).truncatingRemainder(dividingBy: 360)
        let c = 1.9148 * sin(m * rad) + 0.02 * sin(2 * m * rad) + 0.0003 * sin(3 * m * rad)
        let l = (m + c + 180 + 102.9372).truncatingRemainder(dividingBy: 360)
        let jTransit = 2451545.0 + jStar + 0.0053 * sin(m * rad) - 0.0069 * sin(2 * l * rad)
        let sinD = sin(l * rad) * sin(23.4397 * rad)
        let cosW = (sin(-0.833 * rad) - sin(lat * rad) * sinD) / (cos(lat * rad) * cos(asin(sinD)))
        if cosW < -1 || cosW > 1 { return nil }
        let w = acos(cosW) / rad
        func toDate(_ j: Double) -> Date { Date(timeIntervalSince1970: (j - 2440587.5) * 86400) }
        return (toDate(jTransit - w / 360), toDate(jTransit + w / 360))
    }

    // MARK: Checklists

    static let packingTemplates: [(String, [String])] = [
        ("Beach", ["Passport", "Travel insurance documents", "Plug adapters", "Phone charger & power bank", "Sunscreen SPF 30+", "Sunglasses", "Swimwear", "Flip-flops", "Hat", "Basic first-aid kit", "Prescription medicines"]),
        ("City", ["Passport", "Travel insurance documents", "Plug adapters", "Phone charger & power bank", "Comfortable walking shoes", "Light rain jacket", "Day bag", "Printed copy of bookings", "Prescription medicines"]),
        ("Winter", ["Passport", "Travel insurance documents", "Plug adapters", "Thermal layers", "Waterproof jacket", "Gloves & hat", "Lip balm", "Phone charger & power bank", "Prescription medicines"]),
        ("Business", ["Passport", "Laptop & charger", "Plug adapters", "Business cards", "Presentation saved offline", "Smart outfit", "Comfortable shoes", "Travel insurance documents", "Prescription medicines"]),
    ]

    static func packingList(_ template: String, _ stops: [Stop]) -> [String] {
        let countries = tripCountries(stops).compactMap { Packs.all[$0] }
        let plugs = tripPlugs(stops).joined(separator: "/")
        let base = (packingTemplates.first { $0.0 == template }?.1 ?? []).map { $0 == "Plug adapters" ? "Plug adapters (Type \(plugs))" : $0 }
        var extra: [String] = []
        if countries.contains(where: { $0.voltage < 200 }) { extra.append("Voltage converter (110V stop on route)") }
        if countries.contains(where: { !$0.idp.isEmpty }) { extra.append("International Driving Permit") }
        if countries.contains(where: { $0.eu }) { extra.append("GHIC card") }
        return base + extra
    }

    static func readinessItems(_ stops: [Stop]) -> [(String, String)] {
        let cs = tripCountries(stops).compactMap { Packs.all[$0] }
        let countries = cs.count == 1 ? "1 country" : "\(cs.count) countries"
        let plugs = tripPlugs(stops).joined(separator: "/")
        var out: [(String, String)] = [("passport", "Passport valid long enough (see Passport)"), ("insurance", "Travel insurance covers all \(countries)")]
        let eu = cs.filter { $0.eu }
        if !eu.isEmpty { out.append(("ghic", "GHIC card packed for \(eu.map(\.name).joined(separator: ", "))")) }
        for c in cs where !c.eu { out.append(("entry-\(c.code)", "Entry rules done for \(c.name)")) }
        if stops.count > 1 { out.append(("legs", "Transport between all stops booked")) }
        out.append(("bank", "Bank told about travel to \(cs.map(\.name).joined(separator: ", "))"))
        out.append(("roaming", "Roaming or eSIM sorted for \(countries)"))
        out.append(("ice", "Emergency contact and home number saved"))
        out.append(("adapters", "Plug adapters packed: Type \(plugs)"))
        out.append(("embassy", "British embassy details noted for each country"))
        return out
    }

    /// Passport checks against the route: (ok, message).
    static func passportChecks(expiry: Date?, stops: [Stop]) -> [(Bool, String)] {
        guard let expiry else { return [] }
        var out: [(Bool, String)] = []
        let schengen = stops.filter { Packs.all[$0.country]?.schengen == true }
        if let lastOut = schengen.compactMap({ date($0.to) }).max() {
            let need = addMonths(lastOut, 3)
            out.append((expiry >= need, "Schengen: valid 3 months after you leave (\(short.string(from: need)))"))
        }
        for s in stops {
            guard let p = Packs.all[s.country], let arrive = date(s.from), p.passportMonthsOnArrival > 0 else { continue }
            let need = addMonths(arrive, p.passportMonthsOnArrival)
            out.append((expiry >= need, "\(p.name): \(p.passportMonthsOnArrival) months' validity on arrival (\(short.string(from: need)))"))
        }
        if let end = tripEnd(stops) {
            let six = addMonths(end, 6)
            out.append((expiry >= end, "Valid until you return home"))
            out.append((expiry >= six, "6 months left after you get home (\(short.string(from: six))), as many countries require"))
        }
        return out
    }

    /// Whole months of validity left after the trip ends.
    static func monthsAfterTrip(expiry: Date?, stops: [Stop]) -> Int? {
        guard let expiry, let end = tripEnd(stops) else { return nil }
        return cal.dateComponents([.month], from: end, to: expiry).month
    }
}
