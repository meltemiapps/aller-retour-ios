import SwiftUI
#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#else
import AppKit
typealias PlatformImage = NSImage
#endif

/// Colours from Προσευχητάριο: Greek blue on sky glass by day, deep navy at night.
enum Theme {
    static func accent(_ s: ColorScheme) -> Color { s == .dark ? Color(hex: 0x6CB6FF) : Color(hex: 0x0D5EAF) }
    static func hero(_ s: ColorScheme) -> LinearGradient {
        s == .dark
            ? LinearGradient(colors: [Color(hex: 0x1A5591), Color(hex: 0x0F3B6B), Color(hex: 0x082547)], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [Color(hex: 0x5AAEF0), Color(hex: 0x1E74C8), Color(hex: 0x0D5EAF)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    static let danger = Color(hex: 0xC62828)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

/// The app's background. Built-in scenes, or one of the user's own photos (kept on this device).
struct BackdropView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if store.state.backdrop == .photo, let img = PlatformImage(contentsOfFile: store.photoURL.path) {
                    #if canImport(UIKit)
                    Image(uiImage: img).resizable().scaledToFill()
                    #else
                    Image(nsImage: img).resizable().scaledToFill()
                    #endif
                } else {
                    scene(geo.size)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    @ViewBuilder private func scene(_ size: CGSize) -> some View {
        let dark = scheme == .dark
        let (colors, sun, hill, sea): ([UInt32], (UInt32, Double, UnitPoint), (UInt32, Double), (UInt32, Double)) = {
            switch store.state.backdrop {
            case .sunset: return dark ? ([0x3A1C3E, 0x5A2A4E, 0x2E2F66, 0x0E1838], (0xFFAA78, 0.55, UnitPoint(x: 0.3, y: 0.55)), (0x140A1E, 0.6), (0x14204F, 0.6))
                                      : ([0xFFB49A, 0xF59A8A, 0xCC7FAE, 0x5A78BF, 0x23468A], (0xFFE2A0, 0.95, UnitPoint(x: 0.3, y: 0.55)), (0x50285A, 0.4), (0x23468A, 0.6))
            case .olive: return dark ? ([0x16241A, 0x22382A, 0x1A2E20, 0x0D1810], (0xE6F0C8, 0.3, UnitPoint(x: 0.75, y: 0.15)), (0x050C06, 0.6), (0x1E3723, 0.6))
                                     : ([0xE4F0D8, 0xC4DDA8, 0x93B978, 0x5E8A4C, 0x3E6634], (0xFFFAD7, 0.95, UnitPoint(x: 0.75, y: 0.15)), (0x3E6634, 0.45), (0x2E5028, 0.55))
            case .harbour: return dark ? ([0x070C1C, 0x0D1730, 0x10203E, 0x050A16], (0xFFC878, 0.35, UnitPoint(x: 0.2, y: 0.2)), (0x000000, 0.6), (0x142850, 0.55))
                                       : ([0x8FA6C8, 0x6F87B0, 0x4C6593, 0x2B416E], (0xFFD696, 0.6, UnitPoint(x: 0.2, y: 0.2)), (0x1E2C50, 0.5), (0x19284B, 0.6))
            default: return dark ? ([0x0A2240, 0x123E6E, 0x0F3B6B, 0x071A30], (0xD6E9FF, 0.45, UnitPoint(x: 0.78, y: 0.12)), (0x041224, 0.6), (0x1A5591, 0.5))
                                 : ([0x9ACFFA, 0xB9DCFA, 0x8EC3F0, 0x5FA3E2, 0x1E74C8], (0xFFF7DC, 0.95, UnitPoint(x: 0.8, y: 0.12)), (0x0D5EAF, 0.35), (0x0D5EAF, 0.55))
            }
        }()
        ZStack {
            LinearGradient(colors: colors.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(hex: sun.0, alpha: sun.1), .clear], center: sun.2, startRadius: 0, endRadius: max(size.width, size.height) * 0.35)
            Path { p in
                let w = size.width, h = size.height, y0 = h * 0.62
                p.move(to: CGPoint(x: 0, y: y0 + h * 0.10))
                let peaks: [(Double, Double)] = [(0.15, 0.03), (0.28, 0.08), (0.42, 0.0), (0.58, 0.07), (0.72, 0.02), (0.85, 0.06), (1.0, 0.01)]
                for (x, dy) in peaks { p.addLine(to: CGPoint(x: w * x, y: y0 + h * dy)) }
                p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
            }.fill(Color(hex: hill.0, alpha: hill.1))
            Path { p in
                let w = size.width, h = size.height, y0 = h * 0.78
                p.move(to: CGPoint(x: 0, y: y0))
                p.addQuadCurve(to: CGPoint(x: w * 0.5, y: y0 + h * 0.01), control: CGPoint(x: w * 0.25, y: y0 - h * 0.02))
                p.addQuadCurve(to: CGPoint(x: w, y: y0 - h * 0.005), control: CGPoint(x: w * 0.75, y: y0 + h * 0.03))
                p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
            }.fill(Color(hex: sea.0, alpha: sea.1))
        }
    }
}

/// A Liquid Glass card. Clear lets the background show through; Tinted is easier to read.
struct GlassCard<Content: View>: View {
    @Environment(AppStore.self) private var store
    var title: String? = nil
    var trailing: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if title != nil || trailing != nil {
                HStack(alignment: .firstTextBaseline) {
                    if let title { Text(title.uppercased()).font(.caption.weight(.semibold)).tracking(0.6).foregroundStyle(.secondary) }
                    Spacer()
                    if let trailing { Text(trailing).font(.subheadline.weight(.semibold)).foregroundStyle(.tint) }
                }
            }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(store.state.glass == .clear ? .clear : .regular, in: .rect(cornerRadius: 26))
    }
}

struct Bullets: View {
    let items: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { t in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(.tint).frame(width: 6, height: 6).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                    Text(t).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct CheckRow: View {
    let title: String
    var note: String? = nil
    let on: Bool
    var round = true
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: on ? (round ? "checkmark.circle.fill" : "checkmark.square.fill") : (round ? "circle" : "square"))
                    .font(.title3).foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).strikethrough(on && round, color: .secondary).foregroundStyle(on && round ? .secondary : .primary)
                    if let note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

/// Adaptive grid: one column on iPhone, more on iPad and Mac.
struct CardGrid<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 640), spacing: 14, alignment: .top)], alignment: .leading, spacing: 14) { content }
    }
}

/// Standard screen: background, large title, scrolling cards, settings button.
struct Screen<Content: View>: View {
    @Environment(AppStore.self) private var store
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
        }
        .scrollContentBackground(.hidden)
        .background { BackdropView() }
        .navigationTitle(title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { store.showAbout = true } label: { Label("Settings and about", systemImage: "info.circle") }
            }
        }
    }
}
