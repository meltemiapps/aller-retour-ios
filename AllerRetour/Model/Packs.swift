import Foundation

/// Loads the bundled country packs once. No network access, ever.
enum Packs {
    static let all: [String: CountryPack] = {
        var out: [String: CountryPack] = [:]
        let dec = JSONDecoder()
        let urls = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: "packs") ?? Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        for u in urls {
            if let d = try? Data(contentsOf: u), let p = try? dec.decode(CountryPack.self, from: d) {
                out[p.code] = p
            }
        }
        return out
    }()

    static var sorted: [CountryPack] { all.values.sorted { $0.name < $1.name } }
}
