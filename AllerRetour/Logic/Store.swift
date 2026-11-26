import Foundation
import Observation
import SwiftUI

enum AppTab: String, CaseIterable, Hashable {
    case today, plan, money, safety, guide, kit
    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .today: return "clock"
        case .plan: return "map"
        case .money: return "banknote"
        case .safety: return "cross.case"
        case .guide: return "book"
        case .kit: return "checklist"
        }
    }
}

/// The single source of truth. Saved as one JSON file in the app's own container.
@MainActor
@Observable
final class AppStore {
    var state: AppState { didSet { if state != oldValue { save(); Reminders.reschedule(state) } } }
    var tab: AppTab = .today
    var showAbout = false

    private let fileURL: URL
    let photoURL: URL

    init() {
        let dir = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)) ?? FileManager.default.temporaryDirectory
        fileURL = dir.appendingPathComponent("aller-retour-state.json")
        photoURL = dir.appendingPathComponent("backdrop.jpg")
        if let d = try? Data(contentsOf: fileURL), let s = try? JSONDecoder.app.decode(AppState.self, from: d) {
            state = s
        } else {
            var s = AppState()
            for k in ReminderKind.allCases { s.reminders[k.rawValue] = k.defaultOn }
            state = s
        }
    }

    private func save() {
        guard let d = try? JSONEncoder.app.encode(state) else { return }
        try? d.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }

    // MARK: Trip helpers

    var stops: [Stop] { state.stops }
    var activeIndex: Int {
        if let i = TripLogic.stopForDate(state.stops, TripLogic.today()) { return i }
        return min(max(0, state.activeIndex), max(0, state.stops.count - 1))
    }
    var activeStop: Stop? { state.stops.isEmpty ? nil : state.stops[activeIndex] }
    var activePack: CountryPack? { activeStop.flatMap { Packs.all[$0.country] } }

    func rate(for p: CountryPack) -> Double { state.rates[p.currency] ?? p.indicativeRatePerGbp }

    func addStop(country: String, city: String, from: Date, to: Date) {
        guard state.stops.count < maxStops else { return }
        state.stops.append(Stop(country: country, city: city.isEmpty ? (Packs.all[country]?.defaultCity ?? "") : city, from: TripLogic.isoString(from), to: TripLogic.isoString(to)))
        state.onboarded = true
    }

    func extendStay(index: Int, by days: Int) {
        guard state.stops.indices.contains(index), let t = TripLogic.date(state.stops[index].to) else { return }
        let s = state.stops[index]
        state.stops = TripLogic.updateStopDates(state.stops, index: index, from: s.from, to: TripLogic.isoString(TripLogic.addDays(t, days)), shiftLater: true)
    }

    func setReminder(_ k: ReminderKind, _ on: Bool) {
        state.reminders[k.rawValue] = on
        if on { Reminders.requestPermission() }
    }

    func isOn(_ k: ReminderKind) -> Bool { state.reminders[k.rawValue] ?? k.defaultOn }

    // MARK: Backup

    func exportData() -> Data { (try? JSONEncoder.app.encode(state)) ?? Data() }

    func importData(_ d: Data) -> Bool {
        guard let s = try? JSONDecoder.app.decode(AppState.self, from: d) else { return false }
        state = s
        return true
    }

    // MARK: Background photo (stays on device)

    func savePhoto(_ data: Data) {
        try? data.write(to: photoURL, options: [.atomic, .completeFileProtection])
        state.backdrop = .photo
    }
}

extension JSONEncoder {
    static var app: JSONEncoder { let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; e.dateEncodingStrategy = .iso8601; return e }
}
extension JSONDecoder {
    static var app: JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }
}
