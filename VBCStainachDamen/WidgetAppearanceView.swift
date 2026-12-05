import SwiftUI

/// Liquid Glass (iOS 26+) with a Material fallback for iOS 17-25. Used for custom components inside the app only.
struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = 20
    var tint: Color? = nil

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(Glass.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
        } else {
            content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 20, tint: Color? = nil) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius, tint: tint))
    }
}

struct WidgetAppearanceView: View {
    @State private var appearance = AppearanceStore.load()
    @Environment(\.colorScheme) private var colorScheme

    private var tintBinding: Binding<Color> {
        Binding(get: { appearance.tint }, set: { appearance.setTint($0) })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                preview
                customiseSection
                VStack(alignment: .leading, spacing: 6) {
                    Text("Liquid Glass")
                        .font(.footnote.weight(.semibold))
                    Text("Die Widgets haben keinen eigenen Hintergrund. Das Glas zeichnet iOS selbst: Home-Bildschirm lange drücken → Bearbeiten → Anpassen → „Klar“ oder „Getönt“. Hier stellst du nur Akzentfarbe, Schrift, Logos und Informationsdichte ein.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .glassCard()
            }
            .padding()
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Widget-Darstellung")
        .toolbar(.visible, for: .navigationBar)
        .tint(Theme.pink)
        .onChange(of: appearance) { _, newValue in
            AppearanceStore.save(newValue)
        }
    }

    // Preview: content floating on glass, no widget background of our own.

    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if appearance.showLogos {
                    TeamBadge(team: .vbcStainach, size: 28, tint: appearance.tint, filled: false)
                }
                Text("VBC Stainach").font(.subheadline.weight(.bold))
                Spacer()
                Text("1/2").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            Text("NÄCHSTES SPIEL")
                .font(.caption2.weight(.bold))
                .foregroundStyle(appearance.readableTint(onDark: colorScheme == .dark))
            Text("vs. UVC Graz 5").font(.headline)
            if appearance.density != .compact {
                Label("Sporthalle", systemImage: "mappin.and.ellipse")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("Sa., 9. Jan. · 15:00").font(.subheadline.weight(.semibold))
            if appearance.density == .detailed {
                Text("2. Gebietsliga Damen").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fontDesign(appearance.fontDesign.design)
        .glassCard(cornerRadius: 26)
    }

    private var customiseSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("ANPASSEN")
                .font(.caption.weight(.bold)).tracking(1.1)
                .padding(.bottom, 8)
            VStack(spacing: 14) {
                ColorPicker("Akzentfarbe", selection: tintBinding, supportsOpacity: false)

                Picker("Schrift", selection: $appearance.fontDesign) {
                    ForEach(WidgetFontDesign.allCases) { Text($0.title).tag($0) }
                }

                Toggle("Team-Logos anzeigen", isOn: $appearance.showLogos)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Informationsdichte")
                    Picker("Informationsdichte", selection: $appearance.density) {
                        ForEach(InfoDensity.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Button("Zurücksetzen", role: .destructive) {
                    appearance = WidgetAppearance()
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(16)
            .glassCard()
        }
    }
}
