import SwiftUI

struct MoneyView: View {
    @Environment(AppStore.self) private var store
    @State private var amount: Double = 20
    @State private var toLocal = true
    @State private var desc = ""
    @State private var spend: Double? = nil
    @State private var category = "Food"
    private let categories = ["Food", "Transport", "Stay", "Sights", "Shopping", "Other"]

    var body: some View {
        Screen(title: "Money") {
            if let p = store.activePack, let stop = store.activeStop {
                let r = store.rate(for: p)
                CardGrid {
                    GlassCard(title: "Converter") {
                        Text(toLocal ? "£\(fmt(amount)) in \(p.currency)" : "\(p.currencySymbol)\(fmt(amount)) in pounds").foregroundStyle(.secondary)
                        Text(toLocal ? TripLogic.money(amount * r, symbol: p.currencySymbol, currency: p.currency) : TripLogic.money(amount / r, symbol: "£", currency: "GBP"))
                            .font(.system(size: 44, weight: .bold)).foregroundStyle(.tint).contentTransition(.numericText())
                        HStack {
                            ForEach([10.0, 20, 50, 100], id: \.self) { v in
                                Button((toLocal ? "£" : p.currencySymbol) + fmt(v)) { withAnimation { amount = v } }
                                    .buttonStyle(.glass).tint(amount == v ? Theme.accent(.light) : nil)
                            }
                        }
                        TextField("Amount", value: $amount, format: .number).textFieldStyle(.roundedBorder)
                        Button { withAnimation { toLocal.toggle() } } label: { Label("Swap currencies", systemImage: "arrow.left.arrow.right") }.buttonStyle(.glass)
                    }
                    GlassCard(title: "Your rate") {
                        HStack {
                            Text("£1 =")
                            TextField("Rate", value: Binding(get: { store.state.rates[p.currency] ?? p.indicativeRatePerGbp }, set: { store.state.rates[p.currency] = $0 }), format: .number.precision(.fractionLength(2...4)))
                                .textFieldStyle(.roundedBorder).frame(maxWidth: 120)
                            Text(p.currency)
                        }
                        Text("Set the rate your bank or card gives you. The app never goes online, so it never fetches rates.").font(.footnote).foregroundStyle(.secondary)
                    }
                    GlassCard(title: "Add an expense") {
                        TextField("What was it?", text: $desc).textFieldStyle(.roundedBorder)
                        HStack {
                            TextField("Amount in \(p.currency)", value: $spend, format: .number).textFieldStyle(.roundedBorder)
                            Picker("Category", selection: $category) { ForEach(categories, id: \.self) { Text($0) } }.labelsHidden()
                        }
                        Button("Add") {
                            guard let a = spend, a > 0 else { return }
                            store.state.expenses.append(Expense(description: desc.isEmpty ? category : desc, amount: a, country: p.code, stopId: stop.id, category: category))
                            desc = ""; spend = nil
                        }.buttonStyle(.glassProminent).disabled((spend ?? 0) <= 0)
                    }
                    spent
                }
            } else { EmptyTrip() }
        }
    }

    private var spent: some View {
        let ex = store.state.expenses
        let inGbp: (Expense) -> Double = { e in
            guard let p = Packs.all[e.country] else { return e.amount }
            return e.amount / store.rate(for: p)
        }
        let total = ex.reduce(0) { $0 + inGbp($1) }
        let byCat = Dictionary(grouping: ex, by: \.category).mapValues { $0.reduce(0) { $0 + inGbp($1) } }.sorted { $0.value > $1.value }
        return GlassCard(title: "Spent so far", trailing: TripLogic.money(total, symbol: "£", currency: "GBP")) {
            if ex.isEmpty {
                Text("Nothing yet. Expenses are converted to pounds at your rate.").foregroundStyle(.secondary)
            } else {
                Text(byCat.map { "\($0.key) \(TripLogic.money($0.value, symbol: "£", currency: "GBP"))" }.joined(separator: " · ")).font(.subheadline).foregroundStyle(.secondary)
                ForEach(ex.suffix(8).reversed()) { e in
                    HStack {
                        Text(e.description)
                        Spacer()
                        Text(TripLogic.money(e.amount, symbol: Packs.all[e.country]?.currencySymbol ?? "", currency: Packs.all[e.country]?.currency ?? "")).monospacedDigit()
                    }
                    .contextMenu { Button("Delete", role: .destructive) { store.state.expenses.removeAll { $0.id == e.id } } }
                }
            }
        }
    }

    private func fmt(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.2f", v) }
}
