import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Screen(title: "Today") {
            if let stop = store.activeStop, let p = store.activePack {
                hero(stop, p)
                CardGrid {
                    schengen
                    convert(p)
                    emergency(p)
                    upcoming
                    phrase(p)
                }
            } else {
                EmptyTrip()
            }
        }
    }

    private func hero(_ stop: Stop, _ p: CountryPack) -> some View {
        let idx = store.activeIndex
        let start = TripLogic.tripStart(store.stops)
        let end = TripLogic.tripEnd(store.stops)
        let today = TripLogic.today()
        let dayN = start.map { TripLogic.days($0, today) + 1 } ?? 1
        let total = (start != nil && end != nil) ? TripLogic.days(start!, end!) + 1 : 0
        let sun = TripLogic.sunTimes(lat: p.lat, lon: p.lon, day: today)
        let tf: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = TimeZone(identifier: p.timeZone); return f }()
        let next = idx + 1 < store.stops.count ? store.stops[idx + 1] : nil
        return VStack(alignment: .leading, spacing: 8) {
            Text(dayN >= 1 && dayN <= total ? "DAY \(dayN) OF \(total) · STOP \(idx + 1) OF \(store.stops.count)" : "STOP \(idx + 1) OF \(store.stops.count) · \(TripLogic.pretty(stop.from))")
                .font(.footnote.weight(.semibold)).tracking(0.6).opacity(0.9)
            Text("\(stop.city.isEmpty ? p.defaultCity : stop.city), \(p.name)").font(.largeTitle.weight(.bold))
            Text([sun.map { "Sunset \(tf.string(from: $0.set))" }, TripLogic.hoursLabel(TripLogic.hoursVsUk(p.timeZone)), next.map { "Next: \($0.city.isEmpty ? (Packs.all[$0.country]?.name ?? "") : $0.city) on \(TripLogic.pretty($0.from))" }].compactMap { $0 }.joined(separator: " · "))
                .font(.subheadline).opacity(0.92)
            HStack(spacing: 8) {
                chip(p.currency); chip("Plugs " + p.plugs.joined(separator: " / ")); chip(p.voltage == 230 ? "230V" : "\(p.voltage)V")
            }.padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.hero(scheme), in: .rect(cornerRadius: 30))
    }

    private func chip(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6)
            .background(.white.opacity(0.22), in: .capsule).overlay(Capsule().stroke(.white.opacity(0.4)))
    }

    private var schengen: some View {
        let used = TripLogic.schengenMaxDays(store.stops, alreadyUsed: store.state.schengenDaysAlreadyUsed)
        return GlassCard(title: "Schengen 90/180") {
            if TripLogic.hasSchengen(store.stops) {
                Text("\(Text("\(used)").font(.title.weight(.bold)))\(Text(" days used").foregroundStyle(.secondary))")
                ProgressView(value: Double(min(used, 90)), total: 90).tint(used > 80 ? Theme.danger : nil)
                Text(used > 90 ? "Over the limit by \(used - 90) days. Change your dates." : "\(90 - used) days left in this window").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("No Schengen countries on this trip.").foregroundStyle(.secondary)
            }
        }
    }

    private func convert(_ p: CountryPack) -> some View {
        let r = store.rate(for: p)
        return GlassCard(title: "Quick convert") {
            Text("£20 in \(p.currency)").foregroundStyle(.secondary)
            Text(TripLogic.money(20 * r, symbol: p.currencySymbol, currency: p.currency)).font(.largeTitle.weight(.bold)).foregroundStyle(.tint)
            Text("Your rate · works offline").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func emergency(_ p: CountryPack) -> some View {
        let main = p.emergency.first { $0.primary } ?? p.emergency.first
        return GlassCard {
            HStack(spacing: 14) {
                Image(systemName: "cross.case.fill").font(.title2).foregroundStyle(.white).frame(width: 48, height: 48).background(Theme.danger, in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Emergency: \(main?.number ?? "112")").font(.headline)
                    Text(p.emergency.filter { !$0.primary }.prefix(3).map { "\($0.label) \($0.number)" }.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if let main, let url = URL(string: "tel:\(main.number)") {
                    Link("Call", destination: url).buttonStyle(.glassProminent).tint(Theme.danger)
                }
            }
        }
    }

    private var upcoming: some View {
        let items = Reminders.upcoming(store.state)
        return GlassCard(title: "Coming up") {
            if items.isEmpty {
                Text("No reminders scheduled. Turn some on in Kit.").foregroundStyle(.secondary)
            } else {
                ForEach(items) { r in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.kind.title).font(.subheadline.weight(.semibold))
                        Text(Reminders.whenLine(r)).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func phrase(_ p: CountryPack) -> some View {
        let all = p.phrases
        let i = all.isEmpty ? 0 : (Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0) % all.count
        return GlassCard(title: "Phrase of the day") {
            if all.indices.contains(i) {
                Text(all[i].local).font(.title2.weight(.bold))
                Text("\(all[i].pronunciation) · \(all[i].english)").foregroundStyle(.secondary)
            }
        }
    }
}

struct EmptyTrip: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        GlassCard(title: "Welcome") {
            Text("Plan a trip of up to 10 stops, across any of the countries in the app.").fixedSize(horizontal: false, vertical: true)
            Text("Everything stays on this device. No account, no tracking.").font(.subheadline).foregroundStyle(.secondary)
            Button("Add your first stop") { store.tab = .plan }.buttonStyle(.glassProminent)
        }
    }
}
