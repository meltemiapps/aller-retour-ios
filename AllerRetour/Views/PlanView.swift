import SwiftUI

struct PlanView: View {
    @Environment(AppStore.self) private var store
    @State private var adding = false
    @State private var editing: Stop?

    var body: some View {
        @Bindable var store = store
        let warnings = TripLogic.routeWarnings(store.stops)
        Screen(title: "Plan") {
            if store.stops.isEmpty {
                GlassCard(title: "Your route") {
                    Text("Add up to 10 stops, in any order of countries. Dates for later stops move automatically when you extend a stay.").fixedSize(horizontal: false, vertical: true)
                    Button("Add a stop") { adding = true }.buttonStyle(.glassProminent)
                }
            } else {
                CardGrid {
                    GlassCard(title: "Your route", trailing: "\(store.stops.count) of \(maxStops)") {
                        ForEach(Array(store.stops.enumerated()), id: \.element.id) { i, s in
                            let p = Packs.all[s.country]
                            Button { editing = s } label: {
                                HStack(spacing: 14) {
                                    Text("\(i + 1)").font(.headline).frame(width: 40, height: 40)
                                        .foregroundStyle(i == store.activeIndex ? .white : .primary)
                                        .background(i == store.activeIndex ? AnyShapeStyle(.tint) : AnyShapeStyle(.thinMaterial), in: .circle)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(s.city.isEmpty ? (p?.defaultCity ?? "") : s.city), \(p?.name ?? s.country)").font(.headline)
                                        Text("\(TripLogic.pretty(s.from)) – \(TripLogic.pretty(s.to)) · \(TripLogic.nights(s)) nights").font(.subheadline).foregroundStyle(.secondary)
                                        if let w = warnings[i] { Label(w, systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(.orange) }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                        if store.stops.count < maxStops {
                            Button { adding = true } label: { Label("Add a stop", systemImage: "plus") }.buttonStyle(.glass)
                        }
                    }
                    if let s = store.activeStop {
                        GlassCard(title: "Extend my stay in \(s.city.isEmpty ? (Packs.all[s.country]?.name ?? "") : s.city)") {
                            Text("Later stops shift automatically. Schengen days update as you go.").font(.subheadline).foregroundStyle(.secondary)
                            HStack {
                                Button { store.extendStay(index: store.activeIndex, by: -1) } label: { Image(systemName: "minus").frame(width: 28, height: 28) }
                                    .buttonStyle(.glass).accessibilityLabel("One night fewer")
                                Spacer()
                                Text("Leave \(TripLogic.pretty(s.to))").font(.headline)
                                Spacer()
                                Button { store.extendStay(index: store.activeIndex, by: 1) } label: { Image(systemName: "plus").frame(width: 28, height: 28) }
                                    .buttonStyle(.glassProminent).accessibilityLabel("One more night")
                            }
                        }
                    }
                    GlassCard(title: "Schengen 90/180") {
                        let used = TripLogic.schengenMaxDays(store.stops, alreadyUsed: store.state.schengenDaysAlreadyUsed)
                        Text("\(used) of 90 days in any 180-day window").font(.headline)
                        Stepper("Days already used on earlier trips: \(store.state.schengenDaysAlreadyUsed)", value: $store.state.schengenDaysAlreadyUsed, in: 0...90)
                        Text("Arrival and departure days both count.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .sheet(isPresented: $adding) { StopEditor(stop: nil).environment(store) }
        .sheet(item: $editing) { s in StopEditor(stop: s).environment(store) }
    }
}

struct StopEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let stop: Stop?
    @State private var country = "GR"
    @State private var city = ""
    @State private var from = TripLogic.today()
    @State private var to = TripLogic.addDays(TripLogic.today(), 4)
    @State private var shiftLater = true

    var body: some View {
        NavigationStack {
            Form {
                Picker("Country", selection: $country) {
                    ForEach(Packs.sorted) { p in Text("\(p.flag) \(p.name)").tag(p.code) }
                }
                TextField("City or town", text: $city, prompt: Text(Packs.all[country]?.defaultCity ?? "City"))
                DatePicker("Arrive", selection: $from, displayedComponents: .date)
                DatePicker("Leave", selection: $to, in: from..., displayedComponents: .date)
                if stop != nil {
                    Toggle("Move later stops by the same number of days", isOn: $shiftLater)
                    Section {
                        Button("Remove this stop", role: .destructive) {
                            store.state.stops.removeAll { $0.id == stop!.id }
                            dismiss()
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(stop == nil ? "Add a stop" : "Edit stop")
            .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
            .onAppear {
                if let s = stop {
                    country = s.country; city = s.city
                    from = TripLogic.date(s.from) ?? from; to = TripLogic.date(s.to) ?? to
                } else if let last = store.stops.last, let t = TripLogic.date(last.to) {
                    from = t; to = TripLogic.addDays(t, 3)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 360)
        #endif
    }

    private func save() {
        if let s = stop, let i = store.state.stops.firstIndex(where: { $0.id == s.id }) {
            var stops = TripLogic.updateStopDates(store.state.stops, index: i, from: TripLogic.isoString(from), to: TripLogic.isoString(to), shiftLater: shiftLater)
            stops[i].country = country; stops[i].city = city
            store.state.stops = stops
        } else {
            store.addStop(country: country, city: city, from: from, to: to)
        }
        dismiss()
    }
}
