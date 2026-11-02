//
//  CardioLogSheet.swift
//
//  Cardio selbst eintragen, für die Wochen-Quest „2× Cardio“ (Joshi, 27.10.2026).
//  Öffnet sich über die Cardio-Quest im Dashboard. Zeigt darunter die eigenen Einträge dieser Woche.
//  Was Apple Health schon aufgezeichnet hat (z. B. mit der Apple Watch), zählt automatisch und
//  sollte hier nicht noch einmal eingetragen werden, sonst zählt es doppelt.
//

import SwiftUI

struct CardioLogSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var kind: CardioKind = .running
    @State private var minutes = 30
    @State private var date = Date.now
    @State private var showMinutesEntry = false

    private let store = ActivityStore.shared
    private let tracker = ActivityQuestTracker.shared
    private let presets = [20, 30, 45, 60]

    /// Einträge sind nur für diese und die letzte Woche sinnvoll, ältere Wochen sind abgeschlossen.
    private var earliestDate: Date {
        let calendar = ProgressEngine.makeCalendar()
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek) ?? thisWeek
    }

    private var thisWeekEntries: [CardioEntry] {
        let calendar = ProgressEngine.makeCalendar()
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now) else { return [] }
        return store.cardio(in: week)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("Zählt ab \(ActivityQuest.cardioMinutes) Minuten. Was deine Uhr schon in Apple Health aufzeichnet, zählt automatisch und muss nicht hierher.",
                               "Counts from \(ActivityQuest.cardioMinutes) minutes. Anything your watch already records in Apple Health counts automatically, no need to add it here."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)

                        SectionTitle(title: L("Art", "Type"))
                            .padding(.top, 4)
                        FlowLayout(spacing: 8) {
                            ForEach(CardioKind.allCases) { option in
                                FilterChip(title: option.title, selected: kind == option, selectedFill: Theme.data) {
                                    Haptics.tap()
                                    kind = option
                                }
                            }
                        }

                        SectionTitle(title: L("Dauer", "Duration"))
                            .padding(.top, 6)
                        // Wie Gewicht und Wiederholungen im Lift-Fenster: große Zahl in der Mitte,
                        // antippen öffnet den Ziffernblock, darunter − und + (5 Min., Gedrückthalten zählt weiter),
                        // darunter Schnellwahl (Joshi, 27.10.2026: Stepper war schwer lesbar).
                        VStack(spacing: 12) {
                            Button {
                                showMinutesEntry = true
                            } label: {
                                VStack(spacing: 0) {
                                    Text("\(minutes)")
                                        .font(AppFont.number(56))
                                        .foregroundStyle(Theme.fg)
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                    Text(L("Minuten · zum Eintippen antippen", "minutes · tap to type"))
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Theme.muted)
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L("Dauer eintippen", "Type duration"))
                            .accessibilityValue(L("\(minutes) Minuten", "\(minutes) minutes"))

                            HStack(spacing: 10) {
                                RepeatStepButton(symbol: "−", accessibilityText: L("5 Minuten weniger", "5 minutes less")) {
                                    withAnimation(.snappy) { minutes = max(5, minutes - 5) }
                                }
                                RepeatStepButton(symbol: "+", accessibilityText: L("5 Minuten mehr", "5 minutes more")) {
                                    withAnimation(.snappy) { minutes = min(300, minutes + 5) }
                                }
                            }

                            HStack(spacing: 8) {
                                ForEach(presets, id: \.self) { value in
                                    let selected = minutes == value
                                    Button {
                                        Haptics.tap()
                                        withAnimation(.snappy) { minutes = value }
                                    } label: {
                                        Text("\(value)")
                                            .font(AppFont.number(20))
                                            .monospacedDigit()
                                            .foregroundStyle(selected ? Theme.onAccent : Theme.fg)
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .fill(selected ? Theme.ember : Theme.track)
                                            )
                                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(L("\(value) Minuten", "\(value) minutes"))
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }

                            if minutes < ActivityQuest.cardioMinutes {
                                Text(L("Unter \(ActivityQuest.cardioMinutes) Minuten wird gespeichert, zählt aber nicht für die Quest.",
                                       "Under \(ActivityQuest.cardioMinutes) minutes is saved but doesn't count for the quest."))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.goldInk)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .glassCard(padding: 16)

                        DatePicker(L("Wann", "When"), selection: $date, in: earliestDate...Date.now, displayedComponents: [.date])
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.fg)
                            .glassCard(padding: 16)

                        if !thisWeekEntries.isEmpty {
                            SectionTitle(title: L("Eingetragen diese Woche", "Logged this week"))
                                .padding(.top, 6)
                            VStack(spacing: 0) {
                                ForEach(thisWeekEntries) { entry in
                                    entryRow(entry)
                                }
                            }
                            .glassCard(padding: 8)
                        }
                    }
                    .padding(16)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(L("Cardio speichern", "Save cardio")) {
                    save()
                }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .navigationTitle(L("Cardio eintragen", "Log cardio"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .sheet(isPresented: $showMinutesEntry) {
            NumberEntrySheet(title: L("Dauer", "Duration"), unit: L("Min.", "min"), initialValue: "\(minutes)", allowsDecimal: false) { value in
                minutes = min(max(Int(value.rounded()), 1), 300)
            }
        }
    }

    private func entryRow(_ entry: CardioEntry) -> some View {
        let entryKind = CardioKind(rawValue: entry.kind) ?? .other
        return HStack(spacing: 12) {
            Image(systemName: entryKind.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.data)
                .frame(width: 36, height: 36)
                .background(Theme.dataSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entryKind.title + " · " + L("\(entry.minutes) Min.", "\(entry.minutes) min"))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                Text(Fmt.longDay(entry.date))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 4)
            Button {
                Haptics.tap()
                store.deleteCardio(entry)
                Task { await tracker.refresh() }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L("Eintrag löschen", "Delete entry"))
        }
        .padding(.horizontal, 8)
        .accessibilityElement(children: .contain)
    }

    private func save() {
        Haptics.success()
        // Heute: aktuelle Uhrzeit. Anderer Tag: Mittag, damit der Eintrag sicher in diesem Tag liegt.
        let calendar = ProgressEngine.makeCalendar()
        let when = calendar.isDateInToday(date)
            ? Date.now
            : calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        store.addCardio(date: when, minutes: minutes, kind: kind)
        Task { await tracker.refresh() }
        dismiss()
    }
}
