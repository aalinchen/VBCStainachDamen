import SwiftUI

struct AppearanceSettingsView: View {
    @EnvironmentObject private var themeManager: ThemeManager
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var scheme
    @State private var widgetAppearance = AppearanceStore.load()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                preview
                themeSection
                modeSection
                glassSection
                widgetSection
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle("Darstellung")
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: widgetAppearance) { _, newValue in
            AppearanceStore.save(newValue)
        }
    }

    private func header(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption.weight(.bold)).tracking(1.1)
            .foregroundStyle(palette.textSecondary)
    }

    // Preview ------------------------------------------------------------------------

    private var preview: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Vorschau")
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    TeamBadge(team: .vbcStainach, size: 30)
                    Text("VBC Stainach").font(.subheadline.weight(.bold))
                    Spacer()
                    Text("1/2").font(.caption2.weight(.bold)).foregroundStyle(palette.textSecondary)
                }
                Text("NÄCHSTES SPIEL")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.accent)
                Text("vs. UVC Graz 5").font(.headline)
                Label("BORG Monsberger, Graz", systemImage: "mappin.and.ellipse")
                    .font(.caption).foregroundStyle(palette.textSecondary)
                HStack {
                    Text("Sa., 9. Jan. · 15:00").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("Aktiv")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(palette.selection, in: Capsule())
                        .foregroundStyle(palette.onPrimary)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 26)
        }
    }

    // Theme selector --------------------------------------------------------------------

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Design")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(ThemeID.allCases) { id in
                    themeTile(id)
                }
            }
        }
    }

    private func themeTile(_ id: ThemeID) -> some View {
        let p = ThemeCatalog.palette(id, dark: scheme == .dark)
        let selected = themeManager.settings.themeID == id
        return Button {
            themeManager.settings.themeID = id
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: -6) {
                    Circle().fill(p.primary).frame(width: 26, height: 26)
                    Circle().fill(p.secondary).frame(width: 26, height: 26)
                    Circle().fill(p.backgroundTop).frame(width: 26, height: 26)
                        .overlay(Circle().strokeBorder(p.border, lineWidth: 1))
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.selection)
                    }
                }
                Text(id.title).font(.headline).foregroundStyle(palette.text)
                Text(id.subtitle).font(.caption).foregroundStyle(palette.textSecondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 18)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? palette.selection : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(id.title), \(id.subtitle)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    // Display mode and glass ------------------------------------------------------------

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Hell / Dunkel")
            Picker("Darstellung", selection: $themeManager.settings.displayMode) {
                ForEach(DisplayMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var glassSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Glas")
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Glas-Darstellung", isOn: $themeManager.settings.glass)
                Text("Nutzt Liquid Glass ab iOS 26 und Materialien davor. Mit „Transparenz reduzieren“ in den iOS-Bedienungshilfen (oder bei ausgeschaltetem Glas) werden Karten blickdicht in der Themenfarbe gezeichnet.")
                    .font(.caption).foregroundStyle(palette.textSecondary)
            }
            .padding(16)
            .glassCard()
        }
    }

    // Widgets ---------------------------------------------------------------------------------

    private var widgetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Widgets")
            VStack(alignment: .leading, spacing: 14) {
                Picker("Schrift", selection: $widgetAppearance.fontDesign) {
                    ForEach(WidgetFontDesign.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Team-Logos anzeigen", isOn: $widgetAppearance.showLogos)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Layout (Standard für neue Widgets)")
                    Picker("Layout", selection: $widgetAppearance.density) {
                        ForEach(InfoDensity.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Text("Design, Hell/Dunkel, Glas, Layout und Team lassen sich für jedes Widget einzeln ändern: Widget lange drücken → „Widget bearbeiten“. Standardmäßig folgen Widgets den Einstellungen hier.")
                    .font(.caption).foregroundStyle(palette.textSecondary)
                Text("Grenzen von WidgetKit: Auf dem Home-Bildschirm zeichnet iOS selbst das Glas, sobald du „Klar“ oder „Getönt“ wählst (Home-Bildschirm lange drücken → Bearbeiten → Anpassen). Dann gelten Design-Hintergrund und Hell/Dunkel des Widgets nicht; Schrift, Logos und Layout bleiben. Beliebige Hintergrundtransparenz oder eigene Glaseffekte sind in Widgets nicht möglich.")
                    .font(.caption).foregroundStyle(palette.textSecondary)
            }
            .padding(16)
            .glassCard()
        }
    }
}
