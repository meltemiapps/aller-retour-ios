import SwiftUI

struct KitView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var store = store
        let list = TripLogic.packingList(store.state.packTemplate, store.stops)
        let packed = store.state.packed[store.state.packTemplate] ?? []
        let ready = TripLogic.readinessItems(store.stops)
        Screen(title: "Kit") {
            CardGrid {
                GlassCard(title: "Packing list", trailing: "\(packed.filter { $0 < list.count }.count) of \(list.count) packed") {
                    Picker("Trip type", selection: $store.state.packTemplate) {
                        ForEach(TripLogic.packingTemplates, id: \.0) { Text($0.0).tag($0.0) }
                    }.pickerStyle(.segmented)
                    ProgressView(value: Double(packed.filter { $0 < list.count }.count), total: Double(max(1, list.count)))
                    ForEach(Array(list.enumerated()), id: \.offset) { i, item in
                        CheckRow(title: item, on: packed.contains(i)) {
                            var set = store.state.packed[store.state.packTemplate] ?? []
                            if set.contains(i) { set.remove(i) } else { set.insert(i) }
                            store.state.packed[store.state.packTemplate] = set
                        }
                    }
                }
                GlassCard(title: "Ready to go", trailing: "\(ready.filter { store.state.readiness.contains($0.0) }.count) of \(ready.count) done") {
                    ForEach(ready, id: \.0) { key, label in
                        CheckRow(title: label, on: store.state.readiness.contains(key), round: false) {
                            if store.state.readiness.contains(key) { store.state.readiness.remove(key) } else { store.state.readiness.insert(key) }
                        }
                    }
                }
                passport
                reminders
                GlassCard(title: "Medical card") {
                    TextField("Allergies, conditions, medicines, blood type, emergency contact", text: $store.state.medicalNote, axis: .vertical)
                        .lineLimit(3...8).textFieldStyle(.roundedBorder)
                    Text("Kept on this device only. Add it to Medical ID in the Health app if you want it on the lock screen.").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var passport: some View {
        let exp = TripLogic.date(store.state.passportExpiry)
        let checks = TripLogic.passportChecks(expiry: exp, stops: store.stops)
        let months = TripLogic.monthsAfterTrip(expiry: exp, stops: store.stops)
        return GlassCard(title: "Passport") {
            DatePicker("Expires", selection: Binding(
                get: { exp ?? TripLogic.addMonths(TripLogic.today(), 60) },
                set: { store.state.passportExpiry = TripLogic.isoString($0) }), displayedComponents: .date)
                .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            if exp == nil {
                Text("Add your expiry date to check it against your route and get renewal reminders.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                if let m = months {
                    Text(m >= 6 ? "\(m) months left after you get home. Fine for this trip." : m >= 3 ? "Only \(m) months left after you get home. Under the 6 months many countries require. Renew soon." : "Less than 3 months left after this trip. Renew before you travel.")
                        .font(.subheadline).padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background((m >= 6 ? Color.green : Color.orange).opacity(0.18), in: .rect(cornerRadius: 14))
                }
                ForEach(Array(checks.enumerated()), id: \.offset) { _, c in
                    Label(c.1, systemImage: c.0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(c.0 ? Color.green : Color.orange).font(.subheadline)
                }
            }
            Text("Many countries need 6 months left on arrival. Schengen needs 3 months after you leave and a passport issued in the last 10 years.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var reminders: some View {
        @Bindable var store = store
        let planned = Dictionary(uniqueKeysWithValues: Reminders.plan(store.state).map { ($0.kind, $0) })
        let onCount = ReminderKind.allCases.filter { store.isOn($0) }.count
        return GlassCard(title: "Reminders", trailing: "\(onCount) of \(ReminderKind.allCases.count) on") {
            Text("All optional. Scheduled on this device only; nothing is sent to a server.").font(.footnote).foregroundStyle(.secondary)
            ForEach(ReminderKind.allCases) { k in
                Toggle(isOn: Binding(get: { store.isOn(k) }, set: { store.setReminder(k, $0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.title)
                        if let p = planned[k] { Text(Reminders.whenLine(p)).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
            }
            Divider()
            DatePicker("Outbound flight", selection: Binding(
                get: { Reminders.flight(store.state) ?? (TripLogic.tripStart(store.stops) ?? Date()) },
                set: { store.state.flightDeparture = Reminders.flightString($0) }))
            DatePicker("Travel insurance ends", selection: Binding(
                get: { TripLogic.date(store.state.insuranceEnds) ?? TripLogic.addMonths(TripLogic.today(), 12) },
                set: { store.state.insuranceEnds = TripLogic.isoString($0) }), displayedComponents: .date)
                .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            DatePicker("GHIC card expires", selection: Binding(
                get: { TripLogic.date(store.state.ghicExpiry) ?? TripLogic.addMonths(TripLogic.today(), 36) },
                set: { store.state.ghicExpiry = TripLogic.isoString($0) }), displayedComponents: .date)
                .environment(\.timeZone, TimeZone(identifier: "UTC")!)
            HStack {
                timeField("Medication", $store.state.medsTime)
                timeField("Safe check-in", $store.state.safeTime)
            }
        }
    }

    private func timeField(_ label: String, _ s: Binding<String>) -> some View {
        DatePicker(label, selection: Binding(
            get: {
                let p = s.wrappedValue.split(separator: ":").compactMap { Int($0) }
                return Calendar.current.date(bySettingHour: p.first ?? 8, minute: p.count > 1 ? p[1] : 0, second: 0, of: Date()) ?? Date()
            },
            set: { s.wrappedValue = String(format: "%02d:%02d", Calendar.current.component(.hour, from: $0), Calendar.current.component(.minute, from: $0)) }),
            displayedComponents: .hourAndMinute)
    }
}
