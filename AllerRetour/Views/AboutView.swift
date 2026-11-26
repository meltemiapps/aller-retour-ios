import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct AboutView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var photo: PhotosPickerItem?
    @State private var exporting = false
    @State private var importing = false
    @State private var message: String?

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "Version \(v) (\(b))"
    }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Text("AR").font(.title2.weight(.bold)).foregroundStyle(.white).frame(width: 60, height: 60).background(Theme.hero(scheme), in: .rect(cornerRadius: 16))
                        VStack(alignment: .leading) {
                            Text("Aller-Retour").font(.title3.weight(.bold))
                            Text("\(version) · Meltemi Apps").foregroundStyle(.secondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Nothing leaves this device").font(.headline)
                        Text("No account, no ads, no analytics, no tracking. The app makes no network connections. Your trips stay on your device.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Section("Appearance") {
                    Picker("Glass", selection: $store.state.glass) { ForEach(GlassStyle.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    Picker("Background", selection: $store.state.backdrop) {
                        ForEach(Backdrop.allCases.filter { $0 != .photo || FileManager.default.fileExists(atPath: store.photoURL.path) }) { Text($0.rawValue).tag($0) }
                    }
                    PhotosPicker(selection: $photo, matching: .images) { Label("Use one of my photos", systemImage: "photo") }
                    Text("Apple doesn't let apps see your wallpaper, so pick a background here. Your photo is copied into the app and never leaves this device.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Backup") {
                    Button { exporting = true } label: { Label("Export backup to Files", systemImage: "square.and.arrow.up") }
                    Button { importing = true } label: { Label("Restore from backup", systemImage: "square.and.arrow.down") }
                    if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("About") {
                    LabeledContent("Licence", value: "GNU GPL v3 · free forever")
                    LabeledContent("Source code") { Link("github.com/meltemiapps/aller-retour-ios", destination: URL(string: "https://github.com/meltemiapps/aller-retour-ios")!) }
                    LabeledContent("Privacy", value: "No data collected")
                    Text("Country information is a guide only. Check official government travel advice before you travel.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings and about")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .onChange(of: photo) { _, item in
                Task {
                    if let item, let data = try? await item.loadTransferable(type: Data.self) { store.savePhoto(data) }
                }
            }
            .fileExporter(isPresented: $exporting, document: BackupFile(data: store.exportData()), contentType: .json, defaultFilename: "aller-retour-backup") { r in
                message = (try? r.get()) != nil ? "Backup saved." : "Backup not saved."
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
                guard let url = try? r.get() else { return }
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url), store.importData(d) { message = "Backup restored." } else { message = "That file isn't an Aller-Retour backup." }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 600)
        #endif
    }
}
