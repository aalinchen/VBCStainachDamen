import SwiftUI
import UIKit

/// Reads one public page of volleynet.at and shows how it is built (see `PageDiagnostics`). The report can be copied
/// or shared. Meant for the case that a page shows nothing in the app: the report tells what the page really contains.
struct PageStructureView: View {
    @Environment(\.palette) private var palette
    @State private var input: String
    @State private var report = ""
    @State private var running = false
    @State private var copied = false

    init(path: String = "/levels/") {
        _input = State(initialValue: path)
    }

    private var isValid: Bool { ProbePath.normalized(input) != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Liest eine einzelne öffentliche Seite von volleynet.at, so wie die App es sonst auch tut, und beschreibt ihren Aufbau: welche Links und Texte die Auswertung sieht und welche Daten die Seite in Skripten mitbringt. Im Bericht stehen keine Werte aus diesen Skripten.")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                TextField("/levels/62835", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .padding(12)
                    .glassCard(cornerRadius: 14)

                if !isValid {
                    Text("Erlaubt sind nur /levels/…, /teams/… und /matches/… mit einer Nummer.")
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }

                Button {
                    start()
                } label: {
                    HStack(spacing: 8) {
                        Label("Seite lesen", systemImage: "play.circle.fill")
                        if running { ProgressView() }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(palette.primary, in: Capsule())
                    .foregroundStyle(palette.onPrimary)
                }
                .buttonStyle(.plain)
                .disabled(running || !isValid)
                .opacity(running || !isValid ? 0.5 : 1)

                if !report.isEmpty {
                    HStack(spacing: 18) {
                        Button {
                            UIPasteboard.general.string = report
                            copied = true
                        } label: {
                            Label(copied ? "Kopiert" : "Bericht kopieren", systemImage: "doc.on.doc")
                        }
                        ShareLink(item: report) {
                            Label("Teilen", systemImage: "square.and.arrow.up")
                        }
                    }
                    .font(.subheadline.weight(.semibold))

                    Text(report)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle("Seitenaufbau")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .tint(palette.primary)
    }

    private func start() {
        running = true
        copied = false
        let path = input
        Task { @MainActor in
            report = await PageDiagnostics.report(path: path)
            running = false
        }
    }
}
