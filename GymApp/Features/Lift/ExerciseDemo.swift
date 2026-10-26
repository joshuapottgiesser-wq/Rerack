//
//  ExerciseDemo.swift
//
//  Technik-Fotos im Lift-Fenster: wechselt zwischen Start- und Endposition und öffnet
//  auf Wunsch die Anleitung mit Hinweisen und typischen Fehlern (Daten aus `ExerciseGuide`).
//

import SwiftUI

/// Wechselt zwischen Start- und Endfoto einer Übung (sanfte Überblendung).
/// Tippen schaltet sofort um; bei „Bewegung reduzieren“ nur per Tippen.
struct ExerciseDemoImage: View {
    let guide: ExerciseGuide
    var cornerRadius: CGFloat = 22
    var showsLabel = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showEnd = false

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .overlay {
                    ZStack {
                        Image(guide.startImage)
                            .resizable()
                            .scaledToFill()
                        Image(guide.endImage)
                            .resizable()
                            .scaledToFill()
                            .opacity(showEnd ? 1 : 0)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))

            if showsLabel {
                Text(showEnd ? guide.endLabel : guide.startLabel)
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.black.opacity(0.55)))
                    .padding(10)
                    .contentTransition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.35)) { showEnd.toggle() }
        }
        .task(id: guide.slug) {
            showEnd = false
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_900_000_000)
                if Task.isCancelled { break }
                withAnimation(.easeInOut(duration: 0.6)) { showEnd.toggle() }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Foto der Übung: ", "Exercise photo: ") + (showEnd ? guide.endLabel : guide.startLabel))
        .accessibilityAddTraits(.isImage)
    }
}

/// Karte im Lift-Fenster: Foto-Wechsel plus Knopf zu den Technik-Tipps.
struct ExerciseDemoCard: View {
    let name: String
    let guide: ExerciseGuide
    @Binding var collapsed: Bool
    @State private var showGuide = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Label(L("Technik", "Form"), systemImage: "figure.strengthtraining.traditional")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Spacer()
                Button {
                    showGuide = true
                } label: {
                    Text(L("Tipps", "Tips"))
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.ember)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(Capsule().fill(Theme.emberSoft))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Technik-Tipps öffnen", "Open form tips"))

                Button {
                    withAnimation(.snappy) { collapsed.toggle() }
                } label: {
                    Image(systemName: collapsed ? "chevron.down" : "chevron.up")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Theme.track))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(collapsed ? L("Foto einblenden", "Show photo") : L("Foto ausblenden", "Hide photo"))
            }

            if !collapsed {
                ExerciseDemoImage(guide: guide, cornerRadius: 18)
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }
        }
        .glassCard(radius: 24, padding: 8)
        .sheet(isPresented: $showGuide) {
            ExerciseGuideSheet(name: name, guide: guide)
        }
    }
}

/// Ganze Anleitung: großes Foto, „So geht's“, typische Fehler.
struct ExerciseGuideSheet: View {
    let name: String
    let guide: ExerciseGuide
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ExerciseDemoImage(guide: guide)

                    section(title: L("So geht's", "How to"), symbol: "checkmark.circle.fill", tint: Theme.good,
                            items: guide.cues.map { L($0.de, $0.en) })
                    section(title: L("Typische Fehler", "Common mistakes"), symbol: "xmark.circle.fill", tint: Theme.ember,
                            items: guide.mistakes.map { L($0.de, $0.en) })

                    Text(L("Fotos: free-exercise-db (gemeinfrei)", "Photos: free-exercise-db (public domain)"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(Names.show(name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func section(title: String, symbol: String, tint: Color, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .heavy))
                .tracking(0.6)
                .foregroundStyle(Theme.muted)
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: symbol)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(tint)
                    Text(item)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 22, padding: 14)
    }
}
