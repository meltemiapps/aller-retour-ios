import SwiftUI

enum GuideSection: String, CaseIterable, Identifiable {
    case safety = "Safety & emergencies", all = "All", essentials = "Essentials", entry = "Entry", money = "Money", customs = "Customs", driving = "Driving", health = "Health", phrases = "Phrases", menu = "Menu"
    var id: String { rawValue }
}

struct GuideView: View {
    @Environment(AppStore.self) private var store
    @State private var code: String?
    @State private var section: GuideSection = .all
    @State private var query = ""
    @State private var shown: Phrase?

    private var countries: [CountryPack] {
        let trip = TripLogic.tripCountries(store.stops).compactMap { Packs.all[$0] }
        return trip.isEmpty ? Packs.sorted : trip
    }

    var body: some View {
        let p = Packs.all[code ?? store.activeStop?.country ?? countries.first?.code ?? "GR"] ?? Packs.sorted[0]
        Screen(title: "Guide") {
            Picker("Country", selection: Binding(get: { p.code }, set: { code = $0; query = "" })) {
                ForEach(countries) { c in Text("\(c.flag) \(c.name)").tag(c.code) }
            }
            .pickerStyle(.segmented)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(GuideSection.allCases.filter { $0 != .safety || Layout.isPhone }) { s in
                        Button(s.rawValue) { withAnimation { section = s } }
                            .buttonStyle(section == s ? AnyButtonStyle(.glassProminent) : AnyButtonStyle(.glass))
                    }
                }.padding(.vertical, 2)
            }
            CardGrid {
                if Layout.isPhone && show(.safety) {
                    SafetyCards(p: p)
                }
                if show(.essentials) {
                    GlassCard(title: "\(p.name) at a glance") {
                        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                            GridRow { fact("Language", p.language); fact("Currency", "\(p.currency) (\(p.currencySymbol))") }
                            GridRow { fact("Plugs", "Type " + p.plugs.joined(separator: " / ")); fact("Power", "\(p.voltage)V · \(p.frequency)Hz") }
                            GridRow { fact("Drive on the", p.driving.side); fact("Dial the UK", "\(p.exitCode) 44 …") }
                        }
                        Text(p.water).font(.subheadline).foregroundStyle(.secondary)
                    }
                    // On iPhone the Safety section above already lists these, so skip the repeat in "All".
                    if !Layout.isPhone || section == .essentials {
                        GlassCard(title: "Emergency numbers") {
                            ForEach(p.emergency, id: \.self) { e in
                                if let url = URL(string: "tel:\(e.number)") {
                                    Link(destination: url) {
                                        HStack { Text(e.label).foregroundStyle(.primary); Spacer(); Text(e.number).font(.headline).foregroundStyle(e.primary ? Theme.danger : Color.accentColor) }.frame(minHeight: 36)
                                    }
                                }
                            }
                        }
                    }
                }
                if show(.entry) {
                    GlassCard(title: "Entry and documents") {
                        Text(p.schengen ? "Schengen country: your passport must be under 10 years old on entry and valid for 3 months after you leave the Schengen area." : p.passportMonthsOnArrival > 0 ? "Your passport needs at least \(p.passportMonthsOnArrival) months left on arrival." : "Check the passport validity rules before you travel.")
                            .font(.subheadline).padding(12).frame(maxWidth: .infinity, alignment: .leading).background(.thinMaterial, in: .rect(cornerRadius: 14))
                        Bullets(items: p.entry)
                        if !p.idp.isEmpty { Text(p.idp).font(.subheadline) }
                    }
                }
                if show(.money) {
                    GlassCard(title: "Money and tipping") {
                        Text("\(p.currency) · indicative £1 = \(p.currencySymbol)\(String(format: "%.2f", p.indicativeRatePerGbp))").font(.headline)
                        Bullets(items: p.tipping)
                    }
                }
                if show(.customs) {
                    if !p.etiquette.isEmpty { GlassCard(title: "Etiquette") { Bullets(items: p.etiquette) } }
                    if !p.avoid.isEmpty { GlassCard(title: "Things to avoid") { Bullets(items: p.avoid) } }
                    if !p.scams.isEmpty { GlassCard(title: "Common scams") { Bullets(items: p.scams) } }
                }
                if show(.driving) {
                    GlassCard(title: "Driving") {
                        Text("**Drive on the** \(p.driving.side.lowercased())")
                        Text("**Speed limits** \(p.driving.speedLimits)")
                        Text("**Must carry** \(p.driving.mustCarry)")
                        Bullets(items: p.driving.notes)
                    }
                }
                if show(.health) {
                    GlassCard(title: "Medicines and health") {
                        Text(p.medicines)
                        if p.eu { Text("Use your GHIC for state healthcare. Pharmacies show a green cross.").font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
                if show(.phrases) {
                    GlassCard(title: "\(p.language) phrases · tap to show in large text") {
                        ForEach(p.phrases, id: \.self) { ph in
                            Button { shown = ph } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ph.english).font(.headline).foregroundStyle(.primary)
                                        Text("\(ph.local) · \(ph.pronunciation)").font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.up.left.and.arrow.down.right").foregroundStyle(.tint)
                                }.contentShape(Rectangle()).frame(minHeight: 44)
                            }.buttonStyle(.plain)
                        }
                    }
                }
                if show(.menu) {
                    GlassCard(title: "Menu decoder") {
                        TextField("Type a word from the menu", text: $query).textFieldStyle(.roundedBorder)
                        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
                        let items = p.menu.filter { q.isEmpty || "\($0.term) \($0.romanised) \($0.meaning)".lowercased().contains(q) }
                        if items.isEmpty { Text("No match. Try part of the word.").foregroundStyle(.secondary) }
                        ForEach(items, id: \.self) { m in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.romanised.isEmpty ? m.term : "\(m.term) · \(m.romanised)").font(.headline)
                                Text(m.meaning).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        #if os(iOS)
        .fullScreenCover(item: $shown) { ph in PhraseCard(phrase: ph) }
        #else
        .sheet(item: $shown) { ph in PhraseCard(phrase: ph).frame(minWidth: 600, minHeight: 420) }
        #endif
    }

    private func show(_ s: GuideSection) -> Bool { section == .all || section == s }

    private func fact(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(k).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(v).font(.subheadline.weight(.semibold))
        }
    }
}

extension Phrase: Identifiable { var id: String { english + local } }

struct PhraseCard: View {
    let phrase: Phrase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text(phrase.english).font(.title3).opacity(0.9)
            Text(phrase.local).font(.system(size: 56, weight: .bold)).multilineTextAlignment(.center).minimumScaleFactor(0.4)
            Text(phrase.pronunciation).font(.title2).italic().opacity(0.92)
            Spacer()
            Button("Done") { dismiss() }.buttonStyle(.glass).controlSize(.large)
        }
        .foregroundStyle(.white)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.hero(scheme).ignoresSafeArea())
        .onTapGesture { dismiss() }
    }
}

/// Lets a button switch between glass styles at runtime.
struct AnyButtonStyle: PrimitiveButtonStyle {
    private let make: (PrimitiveButtonStyleConfiguration) -> AnyView
    init<S: PrimitiveButtonStyle>(_ s: S) { make = { AnyView(s.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
