import Foundation
import UserNotifications

enum ReminderKind: String, CaseIterable, Identifiable {
    case passport9, passport6, checkin, leave, pack, moveon, schengen, insurance, ghic, meds, safe
    var id: String { rawValue }

    var title: String {
        switch self {
        case .passport9: return "Passport expiry: 9 months before"
        case .passport6: return "Passport expiry: 6 months before"
        case .checkin: return "Online check-in opens"
        case .leave: return "Leave for the airport"
        case .pack: return "Start packing"
        case .moveon: return "Moving on to the next stop"
        case .schengen: return "Schengen days running low"
        case .insurance: return "Travel insurance ends"
        case .ghic: return "GHIC card expires"
        case .meds: return "Take your medication"
        case .safe: return "Let home know you're safe"
        }
    }

    var defaultOn: Bool {
        switch self {
        case .insurance, .ghic, .meds: return false
        default: return true
        }
    }
}

/// Local notifications only: scheduled on this device, never sent to or via a server.
enum Reminders {
    static let prefix = "aller-retour."

    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    struct Planned: Identifiable { let id: String; let kind: ReminderKind; let date: Date?; let body: String; let daily: DateComponents? }

    private static let localDT: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; return f
    }()

    static func flight(_ s: AppState) -> Date? { s.flightDeparture.isEmpty ? nil : localDT.date(from: s.flightDeparture) }
    static func flightString(_ d: Date) -> String { localDT.string(from: d) }

    /// Local wall-clock time on a UTC-stored calendar day.
    private static func at(_ day: Date, hour: Int, minute: Int = 0) -> Date {
        let comps = TripLogic.cal.dateComponents([.year, .month, .day], from: day)
        var c = DateComponents(); c.year = comps.year; c.month = comps.month; c.day = comps.day; c.hour = hour; c.minute = minute
        return Calendar.current.date(from: c) ?? day
    }

    private static func hm(_ s: String) -> DateComponents {
        let p = s.split(separator: ":").compactMap { Int($0) }
        var c = DateComponents(); c.hour = p.first ?? 8; c.minute = p.count > 1 ? p[1] : 0
        return c
    }

    /// Everything that would be scheduled, whether on or off. Used by the UI and the scheduler.
    static func plan(_ s: AppState) -> [Planned] {
        var out: [Planned] = []
        if let exp = TripLogic.date(s.passportExpiry) {
            out.append(Planned(id: "passport9", kind: .passport9, date: at(TripLogic.addMonths(exp, -9), hour: 10), body: "Your passport expires on \(TripLogic.prettyLong(exp)). Renew now so it never limits where you can go.", daily: nil))
            out.append(Planned(id: "passport6", kind: .passport6, date: at(TripLogic.addMonths(exp, -6), hour: 10), body: "Six months left on your passport. Many countries refuse entry below this. Renew it now.", daily: nil))
        } else {
            out.append(Planned(id: "passport9", kind: .passport9, date: nil, body: "Add your passport expiry date in Kit", daily: nil))
            out.append(Planned(id: "passport6", kind: .passport6, date: nil, body: "Add your passport expiry date in Kit", daily: nil))
        }
        let f = flight(s)
        out.append(Planned(id: "checkin", kind: .checkin, date: f.map { $0.addingTimeInterval(-24 * 3600) }, body: "Online check-in usually opens now for your flight.", daily: nil))
        out.append(Planned(id: "leave", kind: .leave, date: f.map { $0.addingTimeInterval(-3 * 3600) }, body: "Time to leave for the airport. Passport, phone, charger.", daily: nil))
        let start = TripLogic.tripStart(s.stops)
        out.append(Planned(id: "pack", kind: .pack, date: start.map { at(TripLogic.addDays($0, -3), hour: 19) }, body: "Three days to go. Open Kit and start packing.", daily: nil))
        let today = TripLogic.today()
        if let i = s.stops.firstIndex(where: { (TripLogic.date($0.to) ?? .distantPast) >= today }), i + 1 < s.stops.count, let leave = TripLogic.date(s.stops[i].to) {
            let next = s.stops[i + 1]
            out.append(Planned(id: "moveon", kind: .moveon, date: at(leave, hour: 9), body: "Today you move on to \(next.city.isEmpty ? (Packs.all[next.country]?.name ?? "your next stop") : next.city).", daily: nil))
        } else {
            out.append(Planned(id: "moveon", kind: .moveon, date: nil, body: "Add more than one stop in Plan", daily: nil))
        }
        let used = TripLogic.schengenMaxDays(s.stops, alreadyUsed: s.schengenDaysAlreadyUsed)
        out.append(Planned(id: "schengen", kind: .schengen, date: used >= 80 ? start.map { at($0, hour: 9) } : nil, body: "You will reach \(used) of 90 Schengen days on this trip. Check your dates.", daily: nil))
        out.append(Planned(id: "insurance", kind: .insurance, date: TripLogic.date(s.insuranceEnds).map { at(TripLogic.addDays($0, -14), hour: 10) }, body: "Your travel insurance ends in two weeks.", daily: nil))
        out.append(Planned(id: "ghic", kind: .ghic, date: TripLogic.date(s.ghicExpiry).map { at(TripLogic.addMonths($0, -1), hour: 10) }, body: "Your GHIC card expires next month. Renewal is free on NHS.uk.", daily: nil))
        out.append(Planned(id: "meds", kind: .meds, date: nil, body: "Time to take your medication.", daily: hm(s.medsTime)))
        out.append(Planned(id: "safe", kind: .safe, date: nil, body: "Let someone at home know you're safe today.", daily: hm(s.safeTime)))
        return out
    }

    /// Text for the "when" line under each switch.
    static func whenLine(_ p: Planned) -> String {
        if let d = p.daily { return String(format: "Daily at %02d:%02d", d.hour ?? 0, d.minute ?? 0) }
        guard let date = p.date else {
            switch p.kind {
            case .checkin, .leave: return "Add your flight time below"
            case .schengen: return "Only if a trip takes you to 80 of 90 days"
            case .insurance: return "Add the policy end date below"
            case .ghic: return "Add the card expiry date below"
            default: return p.body
            }
        }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM yyyy, HH:mm"
        return f.string(from: date) + (date < Date() ? " · passed" : "")
    }

    static func reschedule(_ s: AppState) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ReminderKind.allCases.map { prefix + $0.rawValue })
        for p in plan(s) where s.reminders[p.kind.rawValue] ?? p.kind.defaultOn {
            let content = UNMutableNotificationContent()
            content.title = p.kind.title.components(separatedBy: ":").first ?? p.kind.title
            content.body = p.body
            content.sound = .default
            let trigger: UNNotificationTrigger
            if let d = p.daily {
                trigger = UNCalendarNotificationTrigger(dateMatching: d, repeats: true)
            } else if let date = p.date, date > Date() {
                trigger = UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date), repeats: false)
            } else { continue }
            center.add(UNNotificationRequest(identifier: prefix + p.id, content: content, trigger: trigger))
        }
    }

    /// Upcoming, switched-on reminders for the Today screen.
    static func upcoming(_ s: AppState, limit: Int = 3) -> [Planned] {
        plan(s).filter { (s.reminders[$0.kind.rawValue] ?? $0.kind.defaultOn) && ($0.date.map { $0 > Date() } ?? false) }
            .sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
            .prefix(limit).map { $0 }
    }
}
