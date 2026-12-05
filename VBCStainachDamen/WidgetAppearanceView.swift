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

    private var tintBinding: Binding<Color> {
        Binding(get: { appearance.tint }, set: { appearance.setTint($0) })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                preview
                styleSection
                customiseSection
                Text("Hinweis: Wählst du auf dem Home-Bildschirm „Klar“ oder „Getönt“, ersetzt iOS den Widget-Hintergrund durch sein eigenes Liquid Glass. Dann gelten Akzent, Schrift, Logos und Informationsdichte weiterhin, Stil und Hintergrund nicht.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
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

    // Preview (approximation of the widget in full-colour mode) -------------------

    private var preview: some View {
        let dark = appearance.style == .dark
        return ZStack {
            // Decorative backdrop so the translucency is visible in the preview. Not a wallpaper.
            LinearGradient(colors: [Theme.pink.opacity(0.55), Theme.lavender.opacity(0.7), Color.blue.opacity(0.35)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if appearance.showLogos {
                        TeamBadge(team: .vbcStainach, size: 28, tint: appearance.tint)
                    }
                    Text("VBC Stainach").font(.subheadline.weight(.bold))
                    Spacer()
                    Text("1/2").font(.caption2.weight(.bold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.primary.opacity(0.1), in: Capsule())
                }
                Text("NÄCHSTES SPIEL")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(appearance.readableTint(onDark: dark))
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
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 26, tint: appearance.style == .system ? nil : appearance.tint.opacity(appearance.style.tintStrength * 2))
            .padding(14)
            .environment(\.colorScheme, dark ? .dark : colorSchemeForPreview)
        }
        .fontDesign(appearance.fontDesign.design)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    @Environment(\.colorScheme) private var colorSchemeForPreview

    // Style ----------------------------------------------------------------------

    private var styleSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("DARSTELLUNG")
                .font(.caption.weight(.bold)).tracking(1.1)
                .padding(.bottom, 8)
            VStack(spacing: 0) {
                ForEach(WidgetStyle.allCases) { style in
                    Button {
                        appearance.style = style
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(style.title).font(.headline).foregroundStyle(.primary)
                                Text(style.detail).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if appearance.style == style {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.pink)
                            }
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if style != WidgetStyle.allCases.last { Divider().padding(.leading, 14) }
                }
            }
            .glassCard()
        }
    }

    // Customisation ---------------------------------------------------------------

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

                VStack(alignment: .leading, spacing: 6) {
                    Text("Hintergrund")
                    Picker("Hintergrund", selection: $appearance.background) {
                        ForEach(WidgetBackgroundKind.allCases) { Text($0.title).tag($0) }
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
