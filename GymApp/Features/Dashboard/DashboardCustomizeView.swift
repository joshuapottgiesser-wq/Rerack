//
//  DashboardCustomizeView.swift
//
//  Fenster „Heute anpassen“ (Joshi, 02.11.2026): welche zwei kleinen Kacheln neben dem Wochen-Quadrat
//  stehen, welche breiten Karten in welcher Reihenfolge darunter und welche Übung die Kraftkurve zeigt.
//  Wochen-Quadrat und Hauptbutton bleiben fest. Gespeichert wird sofort (`DashboardLayout`).
//

import SwiftUI

struct DashboardCustomizeView: View {
    /// Übungen mit Gewicht, häufigste zuerst.
    let trackedExercises: [String]

    @Environment(\.dismiss) private var dismiss
    @AppStorage(DashboardLayout.smallTilesKey) private var smallTilesRaw = DashboardLayout.defaultSmallTiles
    @AppStorage(DashboardLayout.cardsKey) private var cardsRaw = DashboardLayout.defaultCards
    @AppStorage(DashboardLayout.strengthExerciseKey) private var strengthExercise = ""
    @AppStorage(TileRelevance.autoKey) private var autoTiles = true

    private var smallTiles: [DashboardSmallTile] { DashboardLayout.smallTiles(from: smallTilesRaw) }
    private var visibleCards: [DashboardCard] { DashboardLayout.cards(from: cardsRaw) }
    private var hiddenCards: [DashboardCard] { DashboardCard.allCases.filter { !visibleCards.contains($0) } }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: L("Kleine Kacheln", "Small tiles"))
                        VStack(spacing: 0) {
                            smallTileRow(L("Oben", "Top"), slot: 0)
                            Divider()
                            smallTileRow(L("Unten", "Bottom"), slot: 1)
                            Divider()
                            Toggle(isOn: $autoTiles) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(L("Passend zur Lage wechseln", "Switch to what matters now"))
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Theme.fg)
                                    Text(L("Nach einem Rekord, kurz vor dem Wochenziel oder am Monatsende kommt die passende Kachel nach vorn. Sonst stehen deine beiden vorn. Seitlich wischen zeigt die anderen.",
                                           "After a record, close to your weekly goal or at month end the fitting tile moves to the front. Otherwise yours stay in front. Swipe sideways for the others."))
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Theme.muted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .tint(Theme.ember)
                            .padding(.vertical, 8)
                        }
                        .glassCard(padding: 14)

                        SectionTitle(title: L("Karten", "Cards"))
                            .padding(.top, 8)
                        VStack(spacing: 0) {
                            ForEach(Array(visibleCards.enumerated()), id: \.element) { index, card in
                                cardRow(card, index: index)
                                if card == DashboardCard.strength, !trackedExercises.isEmpty {
                                    exerciseRow
                                }
                                if index < visibleCards.count - 1 || !hiddenCards.isEmpty {
                                    Divider()
                                }
                            }
                            ForEach(hiddenCards) { card in
                                cardRow(card, index: nil)
                                if card != hiddenCards.last {
                                    Divider()
                                }
                            }
                        }
                        .glassCard(padding: 14)

                        Text(L("Dein Wochenziel und „Training starten“ bleiben immer da. Tipp auf eine Kachel öffnet sie groß.",
                               "Your weekly goal and “Start workout” always stay. Tap any tile to open it large."))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            Haptics.tap()
                            smallTilesRaw = DashboardLayout.defaultSmallTiles
                            cardsRaw = DashboardLayout.defaultCards
                            strengthExercise = ""
                        } label: {
                            Text(L("Standard wiederherstellen", "Restore default"))
                                .font(.system(size: 14, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.muted)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L("Heute anpassen", "Customize Today"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Kleine Kacheln

    private func smallTileRow(_ title: String, slot: Int) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.fg)
            Spacer(minLength: 8)
            Picker(title, selection: smallTileBinding(slot: slot)) {
                ForEach(DashboardSmallTile.allCases) { tile in
                    Text(tile.title).tag(tile)
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.ember)
        }
        .frame(minHeight: 44)
    }

    /// Wählt man die Kachel des anderen Platzes, tauschen beide, damit nie zweimal dieselbe dasteht.
    private func smallTileBinding(slot: Int) -> Binding<DashboardSmallTile> {
        Binding(
            get: { smallTiles[slot] },
            set: { tile in
                var tiles = smallTiles
                if let other = tiles.firstIndex(of: tile), other != slot {
                    tiles.swapAt(other, slot)
                } else {
                    tiles[slot] = tile
                }
                smallTilesRaw = DashboardLayout.raw(tiles)
            }
        )
    }

    // MARK: Karten

    /// `index` ist die Position unter den sichtbaren Karten, `nil` bei ausgeblendeten.
    private func cardRow(_ card: DashboardCard, index: Int?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: card.symbol)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(index == nil ? Theme.muted : Theme.data)
                .frame(width: 26)
                .accessibilityHidden(true)
            Text(card.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(index == nil ? Theme.muted : Theme.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            if let index {
                moveButton(symbol: "chevron.up", label: L("\(card.title) nach oben", "Move \(card.title) up"), enabled: index > 0) {
                    move(from: index, to: index - 1)
                }
                moveButton(symbol: "chevron.down", label: L("\(card.title) nach unten", "Move \(card.title) down"), enabled: index < visibleCards.count - 1) {
                    move(from: index, to: index + 1)
                }
            }
            Toggle(card.title, isOn: cardBinding(card))
                .labelsHidden()
                .tint(Theme.ember)
        }
        .frame(minHeight: 52)
    }

    private func moveButton(symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(enabled ? Theme.fg : Theme.trackStrong)
                .frame(width: 36, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func move(from: Int, to: Int) {
        var cards = visibleCards
        cards.swapAt(from, to)
        cardsRaw = DashboardLayout.raw(cards)
    }

    /// Einblenden hängt die Karte hinten an, Ausblenden nimmt sie heraus.
    private func cardBinding(_ card: DashboardCard) -> Binding<Bool> {
        Binding(
            get: { visibleCards.contains(card) },
            set: { visible in
                var cards = visibleCards
                cards.removeAll { $0 == card }
                if visible {
                    cards.append(card)
                }
                cardsRaw = DashboardLayout.raw(cards)
            }
        )
    }

    // MARK: Übung der Kraftkurve

    private var exerciseRow: some View {
        HStack {
            Text(L("Übung", "Exercise"))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .padding(.leading, 36)
            Spacer(minLength: 8)
            Picker(L("Übung", "Exercise"), selection: exerciseBinding) {
                Text(L("Häufigste Übung", "Most frequent")).tag("")
                ForEach(trackedExercises, id: \.self) { name in
                    Text(Names.show(name)).tag(name)
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.ember)
        }
        .frame(minHeight: 44)
    }

    /// Eine Übung, die es nicht mehr gibt, zählt als „häufigste“, sonst wäre im Picker nichts ausgewählt.
    private var exerciseBinding: Binding<String> {
        Binding(
            get: { trackedExercises.contains(strengthExercise) ? strengthExercise : "" },
            set: { strengthExercise = $0 }
        )
    }
}
