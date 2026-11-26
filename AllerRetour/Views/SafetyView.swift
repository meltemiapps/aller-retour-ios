import SwiftUI
import CoreLocation

/// Safety tab on iPad and Mac. On iPhone the same cards are the first section of Guide.
struct SafetyView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Screen(title: "Safety") {
            if let p = store.activePack {
                CardGrid { SafetyCards(p: p) }
            } else { EmptyTrip() }
        }
    }
}

/// Emergency numbers, call home, "I am here" and drop a pin, for one country.
struct SafetyCards: View {
    @Environment(AppStore.self) private var store
    let p: CountryPack
    @State private var loc = OneShotLocation()
    @State private var pinning = false

    var body: some View {
        @Bindable var store = store
        Group {
                    GlassCard(title: "Emergency numbers · \(p.name)") {
                        ForEach(p.emergency, id: \.self) { e in
                            if let url = URL(string: "tel:\(e.number)") {
                                Link(destination: url) {
                                    HStack {
                                        Text(e.label).foregroundStyle(.primary)
                                        Spacer()
                                        Text(e.number).font(.title3.weight(.bold)).foregroundStyle(e.primary ? Theme.danger : Color.accentColor)
                                    }.frame(minHeight: 40)
                                }
                            }
                        }
                    }
                    GlassCard(title: "Call home") {
                        TextField("UK number to call", text: $store.state.homeNumber).textFieldStyle(.roundedBorder)
                            #if os(iOS)
                            .keyboardType(.phonePad)
                            #endif
                        if let d = TripLogic.ukDial(store.state.homeNumber, exitCode: p.exitCode) {
                            Text("From \(p.name), dial \(d.fromHere) or \(d.international)").font(.subheadline)
                            let ct = TripLogic.callTime()
                            Label(ct == .good ? "Good time to call the UK" : ct == .borderline ? "It's early or late in the UK" : "It's night in the UK",
                                  systemImage: ct == .good ? "checkmark.circle" : "moon").font(.footnote).foregroundStyle(ct == .good ? Color.green : Color.orange)
                            if let url = URL(string: d.tel) { Link("Call home", destination: url).buttonStyle(.glassProminent) }
                        } else {
                            Text("Save a number once and the app formats it for dialling from wherever you are.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    GlassCard(title: "I am here") {
                        if let l = loc.last {
                            let text = String(format: "My location: %.5f, %.5f (accuracy about %.0f m)", l.coordinate.latitude, l.coordinate.longitude, l.horizontalAccuracy)
                            Text(text).textSelection(.enabled)
                            ShareLink(item: text) { Label("Share as text", systemImage: "square.and.arrow.up") }.buttonStyle(.glass)
                        } else {
                            Text("Shows your position as text, ready to read out or send. Only when you tap.").foregroundStyle(.secondary)
                        }
                        if let e = loc.error { Text(e).font(.footnote).foregroundStyle(.orange) }
                        Button { pinning = false; loc.request() } label: { Label(loc.busy ? "Finding you…" : "Show where I am", systemImage: "location") }
                            .buttonStyle(.glassProminent).disabled(loc.busy)
                    }
                    GlassCard(title: "Drop a pin") {
                        if let pin = store.state.pin {
                            Text(pin.label).font(.headline)
                            if let l = loc.last {
                                let d = TripLogic.distanceMetres(l.coordinate.latitude, l.coordinate.longitude, pin.lat, pin.lon)
                                let b = TripLogic.bearingDegrees(l.coordinate.latitude, l.coordinate.longitude, pin.lat, pin.lon)
                                Text("\(TripLogic.distanceLabel(d)) to the \(TripLogic.compassPoint(b)) (\(Int(b))°)").font(.title3.weight(.semibold))
                            } else {
                                Text("Tap Update to see how far and which way.").foregroundStyle(.secondary)
                            }
                            HStack {
                                Button("Update") { loc.request() }.buttonStyle(.glass)
                                Button("Clear pin", role: .destructive) { store.state.pin = nil }.buttonStyle(.glass)
                            }
                        } else {
                            Text("Save where you parked or your hotel, then find your way back without a map or data.").foregroundStyle(.secondary)
                            Button { pinning = true; loc.request() } label: { Label("Pin this spot", systemImage: "mappin.and.ellipse") }.buttonStyle(.glassProminent)
                        }
                    }
        }
        .onChange(of: loc.last) { _, l in
                    if pinning, let l {
                        store.state.pin = Pin(label: "Pinned \(Date().formatted(date: .abbreviated, time: .shortened))", lat: l.coordinate.latitude, lon: l.coordinate.longitude, savedAt: Date())
                        pinning = false
                    }
                }
    }
}
