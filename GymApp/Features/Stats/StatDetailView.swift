//
//  StatDetailView.swift
//
//  Großansicht einer Statistik (Joshi, 02.11.2026). Öffnet sich beim Antippen einer Kachel im
//  Heute- oder Statistik-Tab: Zeitraum, großes Diagramm zum Ablesen einzelner Wochen, Kennzahlen.
//  Alle Zahlen kommen aus der `ProgressEngine`, die die Kachel schon benutzt.
//  Kraftkurve: per Schalter zusätzlich das Volumen der Übung pro Woche als Balken mit eigener Achse rechts
//  (Joshi, 08.11.2026, `VolumeOverlay`). Die allgemeine Volumen-Kachel bleibt.
//

import SwiftUI
import Charts

struct StatDetailView: View {
    let stat: StatDetail
    let engine: ProgressEngine

    @Environment(\.dismiss) private var dismiss
    /// Zeitraum in Wochen. 0 = alles seit dem ersten Training.
    @State private var rangeWeeks: Int
    @State private var exercise: String?
    @State private var selectedDate: Date?
    @State private var showLastWeek = false
    @State private var paywallFeature: ProFeature?
    /// Kraftkurve: Volumen der Übung als zweiten Graphen einblenden (Joshi, 08.11.2026). Wird gemerkt.
    @AppStorage("strengthShowVolume") private var showVolume = false

    init(stat: StatDetail, engine: ProgressEngine, initialRange: Int = 12) {
        self.stat = stat
        self.engine = engine
        // „Volumen und Kraft“ rechnet mit mindestens 12 Wochen und bietet 4 Wochen nicht an.
        _rangeWeeks = State(initialValue: stat == .volumeStrength && initialRange == 4 ? 12 : initialRange)
        if case .strength(let name) = stat {
            _exercise = State(initialValue: name)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        content
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(stat.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Fertig", "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .proPaywall($paywallFeature)
    }

    @ViewBuilder
    private var content: some View {
        switch stat {
        case .week: seriesContent(weekMetric)
        case .volume: seriesContent(volumeMetric)
        case .sets: seriesContent(setsMetric)
        case .strength: strengthContent
        case .streak: streakContent
        case .records: recordsContent
        case .calendar: calendarContent
        case .muscles: musclesContent
        case .volumeStrength: volumeStrengthContent
        case .stalls: stallsContent
        }
    }

    // MARK: Zeitraum

    private var weekCount: Int {
        rangeWeeks == 0 ? engine.weeksSinceFirstWorkout : rangeWeeks
    }

    /// Ab mehr als 12 Wochen Monat und Jahr an der Zeitachse, sonst Tag und Monat.
    private var axisFormat: Date.FormatStyle {
        rangeWeeks == 0 || rangeWeeks > 12
            ? Date.FormatStyle().month(.abbreviated).year(.twoDigits)
            : Date.FormatStyle().day().month(.abbreviated)
    }

    private func rangePicker(includeFourWeeks: Bool = true) -> some View {
        Picker(L("Zeitraum", "Range"), selection: $rangeWeeks) {
            if includeFourWeeks {
                Text("4 W").tag(4)
            }
            Text("12 W").tag(12)
            Text(L("1 J", "1 Y")).tag(52)
            Text(L("Alle", "All")).tag(0)
        }
        .pickerStyle(.segmented)
        .onChange(of: rangeWeeks) { _, _ in selectedDate = nil }
    }

    // MARK: Verläufe

    @ViewBuilder
    private func seriesContent(_ metric: SeriesMetric) -> some View {
        rangePicker()
        seriesBody(metric)
    }

    @ViewBuilder
    private func seriesBody(_ metric: SeriesMetric) -> some View {
        let selected = nearestPoint(to: selectedDate, in: metric.points)

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(selected.map { L("Woche vom \(Fmt.shortDay($0.weekStart))", "Week of \(Fmt.shortDay($0.weekStart))") } ?? metric.currentLabel)
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
                Text(metric.format(selected?.value ?? metric.points.last?.value ?? 0))
                    .font(AppFont.number(48))
                    .foregroundStyle(Theme.fg)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let overlay = metric.overlay {
                    let week = selected?.weekStart ?? metric.points.last?.weekStart
                    Text(L("Volumen: ", "Volume: ") + VolumeOverlay.text(week.map(overlay.value(at:)) ?? 0))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                }
            }
            .accessibilityElement(children: .combine)

            SeriesChart(metric: metric, axisFormat: axisFormat, selected: selected, selectedDate: $selectedDate)
                .frame(height: 300)
                .accessibilityLabel(L("Diagramm \(stat.title)", "Chart \(stat.title)"))

            if metric.overlay != nil {
                volumeLegend
            }

            Text(L("Zum Ablesen einer Woche übers Diagramm fahren.", "Drag across the chart to read a single week."))
                .font(AppFont.label)
                .foregroundStyle(Theme.muted)
        }
        .glassCard(radius: 30, padding: 18)

        tileGrid(metric.tiles)
    }

    private func nearestPoint(to date: Date?, in points: [WeekValue]) -> WeekValue? {
        guard let date else { return nil }
        return points.min { abs($0.weekStart.timeIntervalSince(date)) < abs($1.weekStart.timeIntervalSince(date)) }
    }

    /// Durchschnitt ohne die laufende Woche, sonst zieht eine gerade erst begonnene Woche ihn nach unten.
    private func averageOfPastWeeks(_ points: [WeekValue]) -> Double {
        let past = points.count > 1 ? Array(points.dropLast()) : points
        return past.map(\.value).reduce(0, +) / Double(max(past.count, 1))
    }

    private var weekMetric: SeriesMetric {
        let points = engine.weeklyFullTrainings(weeks: weekCount)
        let values = points.map(\.value)
        let reached = values.filter { $0 >= Double(engine.weeklyGoal) }.count
        return SeriesMetric(
            points: points,
            bars: true,
            color: Theme.ember,
            goal: Double(engine.weeklyGoal),
            currentLabel: L("Diese Woche", "This week"),
            format: { Fmt.int(Int($0)) },
            tiles: [
                StatTile(title: L("Diese Woche", "This week"), value: Fmt.int(Int(values.last ?? 0))),
                StatTile(title: L("Beste Woche", "Best week"), value: Fmt.int(Int(values.max() ?? 0))),
                StatTile(title: L("Ø pro Woche", "Avg. per week"), value: Fmt.decimal(averageOfPastWeeks(points))),
                StatTile(title: L("Wochenziel geschafft", "Weekly goal reached"), value: "\(reached) / \(values.count)")
            ]
        )
    }

    private var volumeMetric: SeriesMetric {
        let points = engine.weeklyVolumes(weeks: weekCount)
        let values = points.map(\.value)
        return SeriesMetric(
            points: points,
            displayScale: 1000,
            currentLabel: L("Diese Woche", "This week"),
            format: { Fmt.tons($0) },
            tiles: [
                StatTile(title: L("Diese Woche", "This week"), value: Fmt.tons(values.last ?? 0)),
                StatTile(title: L("Beste Woche", "Best week"), value: Fmt.tons(values.max() ?? 0)),
                StatTile(title: L("Ø pro Woche", "Avg. per week"), value: Fmt.tons(averageOfPastWeeks(points))),
                StatTile(title: L("Im Zeitraum", "In this range"), value: Fmt.tons(values.reduce(0, +)))
            ]
        )
    }

    private var setsMetric: SeriesMetric {
        let points = engine.weeklyDoneSets(weeks: weekCount)
        let values = points.map(\.value)
        return SeriesMetric(
            points: points,
            bars: true,
            currentLabel: L("Diese Woche", "This week"),
            format: { Fmt.int(Int($0)) },
            tiles: [
                StatTile(title: L("Diese Woche", "This week"), value: Fmt.int(Int(values.last ?? 0))),
                StatTile(title: L("Beste Woche", "Best week"), value: Fmt.int(Int(values.max() ?? 0))),
                StatTile(title: L("Ø pro Woche", "Avg. per week"), value: Fmt.decimal(averageOfPastWeeks(points))),
                StatTile(title: L("Im Zeitraum", "In this range"), value: Fmt.int(Int(values.reduce(0, +))))
            ]
        )
    }

    // MARK: Kraftkurve

    @ViewBuilder
    private var strengthContent: some View {
        let tracked = engine.trackedExercises
        if let current = exercise ?? tracked.first {
            rangePicker()
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(tracked, id: \.self) { name in
                        FilterChip(title: Names.show(name), selected: name == current, selectedFill: Theme.data) {
                            exercise = name
                            selectedDate = nil
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)

            Toggle(isOn: Binding(
                get: { showVolume },
                set: { on in withAnimation(.snappy) { showVolume = on } }
            )) {
                Text(L("Volumen der Übung zeigen", "Show exercise volume"))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
            }
            .tint(Theme.ember)
            .glassCard(radius: 18, padding: 12)

            let metric = strengthMetric(exercise: current)
            if metric.points.isEmpty {
                emptyHint(L("Für diesen Zeitraum gibt es noch keine Sätze mit Gewicht.", "No weighted sets in this range yet."))
            } else {
                seriesBody(metric)
            }
        } else {
            emptyHint(L("Nach ein paar Trainings mit Gewicht siehst du hier deine Kraftkurve.", "After a few weighted workouts you'll see your strength curve here."))
        }
    }

    private func strengthMetric(exercise: String) -> SeriesMetric {
        let points = engine.e1RMSeries(exercise: exercise, weeks: weekCount)
        let diff = (points.last?.value ?? 0) - (points.first?.value ?? 0)
        // Gleiche Schwelle und Formulierung wie auf den Kacheln.
        let change = diff >= 0.5 ? "+" + Fmt.kg(diff) + " kg" : (diff <= -0.5 ? "−" + Fmt.kg(abs(diff)) + " kg" : L("stabil", "steady"))
        var tiles = [
            StatTile(title: L("Aktuell", "Current"), value: Fmt.kg(points.last?.value ?? 0) + " kg"),
            StatTile(title: L("Bestwert", "Best"), value: Fmt.kg(points.map(\.value).max() ?? 0) + " kg"),
            StatTile(title: L("Veränderung", "Change"), value: change),
            StatTile(title: L("Wochen mit Daten", "Weeks with data"), value: Fmt.int(points.count))
        ]
        // Volumen der Übung pro Woche als zweiter Graph (Schalter, Joshi 08.11.2026). Die allgemeine
        // Volumen-Kachel bleibt, das hier ist nur die gewählte Übung.
        var overlay: VolumeOverlay?
        if showVolume {
            let volumes = engine.exerciseVolumeSeries(exercise: exercise, weeks: weekCount)
            let values = volumes.map(\.value)
            tiles += [
                StatTile(title: L("Bestes Wochenvolumen", "Best weekly volume"), value: VolumeOverlay.text(values.max() ?? 0)),
                StatTile(title: L("Volumen im Zeitraum", "Volume in range"), value: VolumeOverlay.text(values.reduce(0, +)))
            ]
            if !volumes.isEmpty {
                overlay = VolumeOverlay(points: volumes, weeks: weekCount)
            }
        }
        return SeriesMetric(
            points: points,
            currentLabel: L("Geschätztes Maximum (e1RM)", "Estimated max (e1RM)"),
            format: { Fmt.kg($0) + " kg" },
            tiles: tiles,
            overlay: overlay
        )
    }

    /// Legende für Kraftkurve mit Volumen: Linie = e1RM (linke Achse), Balken = Volumen (rechte Achse).
    /// Form statt nur Farbe, damit beides auch ohne Farbunterschied auseinanderzuhalten ist.
    private var volumeLegend: some View {
        HStack(spacing: 16) {
            HStack(spacing: 6) {
                Capsule().fill(Theme.data).frame(width: 16, height: 3)
                Text(L("e1RM, links", "e1RM, left"))
            }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Theme.data.opacity(VolumeOverlay.opacity))
                    .frame(width: 10, height: 12)
                Text(L("Volumen pro Woche, rechts", "Volume per week, right"))
            }
        }
        .font(AppFont.label)
        .foregroundStyle(Theme.muted)
        .accessibilityElement(children: .combine)
    }

    // MARK: Streak

    @ViewBuilder
    private var streakContent: some View {
        let weeks = engine.weeksBack(min(52, engine.weeksSinceFirstWorkout))
        let reached = weeks.filter { engine.goalReached(inWeekOf: $0) }.count

        tileGrid([
            StatTile(title: L("Aktuelle Serie", "Current streak"), value: L("\(engine.streakWeeks) Wo.", "\(engine.streakWeeks) wk")),
            StatTile(title: L("Längste Serie", "Longest streak"), value: L("\(engine.longestStreakWeeks) Wo.", "\(engine.longestStreakWeeks) wk"))
        ])

        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: L("Wochenziel geschafft", "Weekly goal reached"), detail: "\(reached) / \(weeks.count)")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 13), spacing: 4) {
                ForEach(weeks, id: \.self) { week in
                    streakCell(week: week)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(L("Wochenziel in \(reached) von \(weeks.count) Wochen geschafft", "Weekly goal reached in \(reached) of \(weeks.count) weeks"))
            Text(L("Ziel: \(engine.weeklyGoal) pro Woche. Die laufende Woche bricht deine Serie nicht.", "Goal: \(engine.weeklyGoal) per week. The current week never breaks your streak."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(padding: 16)
    }

    @ViewBuilder
    private func streakCell(week: Date) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        if engine.goalReached(inWeekOf: week) {
            shape.fill(Theme.ember).aspectRatio(1, contentMode: .fit)
        } else if week == engine.currentWeekStart {
            shape.strokeBorder(Theme.ember, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).aspectRatio(1, contentMode: .fit)
        } else {
            shape.fill(Theme.track).aspectRatio(1, contentMode: .fit)
        }
    }

    // MARK: Rekorde

    @ViewBuilder
    private var recordsContent: some View {
        let dates = engine.recordDates
        let days = recordDays(dates)

        tileGrid([
            StatTile(title: L("Diese Woche", "This week"), value: Fmt.int(engine.recordsThisWeek)),
            StatTile(title: L("Dieser Monat", "This month"), value: Fmt.int(dates.filter { engine.calendar.isDate($0.date, equalTo: engine.now, toGranularity: .month) }.count))
        ])

        if days.isEmpty {
            emptyHint(L("Dein erster Rekord landet hier.", "Your first record will show up here."))
        } else {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle(title: L("Letzte Rekorde", "Latest records"), detail: L("\(Fmt.int(dates.count)) gesamt", "\(Fmt.int(dates.count)) total"))
                    .padding(.bottom, 6)
                ForEach(days.prefix(60)) { day in
                    HStack(spacing: 10) {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.gold)
                            .accessibilityHidden(true)
                        Text(Names.show(day.name))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.fg)
                            .lineLimit(1)
                        if day.count > 1 {
                            Text("×\(day.count)")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(Theme.goldInk)
                        }
                        Spacer(minLength: 8)
                        Text(day.date.formatted(.dateTime.day().month(.abbreviated).year(.twoDigits).locale(AppLanguage.locale)))
                            .font(AppFont.label)
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
            .glassCard(padding: 16)
        }
    }

    /// Mehrere Rekorde derselben Übung an einem Tag ergeben eine Zeile. Neueste zuerst.
    private func recordDays(_ dates: [(name: String, date: Date)]) -> [RecordDay] {
        var result: [String: RecordDay] = [:]
        for record in dates {
            let day = engine.calendar.startOfDay(for: record.date)
            let key = "\(record.name)|\(day.timeIntervalSince1970)"
            result[key, default: RecordDay(id: key, name: record.name, date: day, count: 0)].count += 1
        }
        return result.values.sorted { $0.date == $1.date ? $0.name < $1.name : $0.date > $1.date }
    }

    // MARK: Kalender

    @ViewBuilder
    private var calendarContent: some View {
        let levels = engine.dayLevels(weeks: 52)
        let starts = engine.weeksBack(52)
        let trained = levels.flatMap { $0 }.filter { $0 > 0 }.count
        let trained12 = levels.suffix(12).flatMap { $0 }.filter { $0 > 0 }.count

        tileGrid([
            StatTile(title: L("Dieser Monat", "This month"), value: L("\(engine.trainingDaysThisMonth) Tage", "\(engine.trainingDaysThisMonth) days")),
            StatTile(title: L("12 Wochen", "12 weeks"), value: L("\(trained12) Tage", "\(trained12) days")),
            StatTile(title: L("52 Wochen", "52 weeks"), value: L("\(trained) Tage", "\(trained) days")),
            StatTile(title: L("Ø pro Woche", "Avg. per week"), value: Fmt.decimal(Double(trained) / Double(max(min(52, engine.weeksSinceFirstWorkout), 1))))
        ])

        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(0..<levels.count, id: \.self) { week in
                        VStack(spacing: 4) {
                            monthLabel(week: week, starts: starts)
                            ForEach(0..<7, id: \.self) { day in
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(HeatmapStyle.colors[min(levels[week][day], 3)])
                                    .frame(width: 24, height: 24)
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.trailing)
            .accessibilityElement()
            .accessibilityLabel(L("Trainingskalender: \(trained) Trainingstage in 52 Wochen", "Training calendar: \(trained) training days in 52 weeks"))
            HeatmapLegend()
        }
        .glassCard(padding: 16)
    }

    /// Monatsname über der ersten Woche eines Monats. Er darf über die schmale Spalte hinausragen.
    private func monthLabel(week: Int, starts: [Date]) -> some View {
        let start = starts[week]
        let isNewMonth = week == 0 || !engine.calendar.isDate(start, equalTo: starts[week - 1], toGranularity: .month)
        return ZStack(alignment: .leading) {
            if isNewMonth {
                Text(start.formatted(.dateTime.month(.abbreviated).locale(AppLanguage.locale)))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .fixedSize()
            }
        }
        .frame(width: 24, height: 16, alignment: .leading)
    }

    // MARK: Muskelbalance

    @ViewBuilder
    private var musclesContent: some View {
        Picker(L("Woche", "Week"), selection: $showLastWeek) {
            Text(L("Diese Woche", "This week")).tag(false)
            Text(L("Letzte Woche", "Last week")).tag(true)
        }
        .pickerStyle(.segmented)

        let week = showLastWeek ? engine.weeksBack(2)[0] : engine.currentWeekStart
        VStack(alignment: .leading, spacing: 18) {
            SectionTitle(title: L("Arbeitssätze", "Working sets"), detail: L("Zielbereich pro Muskel", "Target range per muscle"))
            MuscleBalanceList(sets: engine.muscleSets(inWeekOf: week))
        }
        .glassCard(padding: 16)
    }

    // MARK: Volumen und Kraft

    @ViewBuilder
    private var volumeStrengthContent: some View {
        rangePicker(includeFourWeeks: false)
        let weeks = max(VolumeStrength.weeks, weekCount)
        let rows = engine.volumeStrength(weeks: weeks)
        let hintRows = weeks == VolumeStrength.weeks ? rows : engine.volumeStrength()
        VolumeStrengthCard(rows: rows, weeks: weeks, hintRows: hintRows, onLocked: { paywallFeature = .coach }, chartHeight: 340)
    }

    // MARK: Stagnierende Lifts

    @ViewBuilder
    private var stallsContent: some View {
        let lifts = engine.stalledLifts
        Text(L("Zählt nur Lifts, die du gerade machst: mindestens 3 Einheiten in den letzten 4 Wochen. Stagniert heißt: seit 6 Wochen kein neues bestes e1RM. Nach einer Pause von über 4 Wochen in einer Übung beginnt die Rechnung neu.",
               "Only lifts you are doing right now count: at least 3 sessions in the last 4 weeks. Stalled means no new best e1RM for 6 weeks. After a break of more than 4 weeks in an exercise, counting starts over."))
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
        if lifts.isEmpty {
            Text(L("Gerade stagniert keiner deiner Lifts.", "None of your lifts has stalled right now."))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(padding: 16)
        } else {
            ForEach(lifts) { lift in
                StalledLiftDetailCard(lift: lift)
            }
            // Ehrlich bleiben: Dass eine Variante schneller aus dem Plateau hilft als dranbleiben, ist nicht sicher belegt.
            Text(L("Eine Variante trainiert dieselben Muskeln mit einem anderen Reiz, zur alten Übung kannst du jederzeit zurück. Ob Sätze oder Trainingstage fehlen, zeigt „Volumen und Kraft“.",
                   "A variation trains the same muscles with a different stimulus, and you can switch back any time. “Volume and strength” shows whether sets or training days are missing."))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Teile

    private func tileGrid(_ tiles: [StatTile]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(tiles) { tile in
                VStack(alignment: .leading, spacing: 2) {
                    Text(tile.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(tile.value)
                        .font(AppFont.number(28))
                        .foregroundStyle(Theme.fg)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(radius: 18, padding: 12)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func emptyHint(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 120)
            .multilineTextAlignment(.center)
            .glassCard(padding: 16)
    }
}

// MARK: - Daten

private struct StatTile: Identifiable {
    let title: String
    let value: String

    var id: String { title }
}

private struct RecordDay: Identifiable {
    let id: String
    let name: String
    let date: Date
    var count: Int
}

/// Ein Wochenverlauf für `SeriesChart` samt Kennzahlen darunter.
private struct SeriesMetric {
    let points: [WeekValue]
    /// Teiler für die Diagramm-Achse, z. B. 1000 für Tonnen.
    var displayScale: Double = 1
    var bars = false
    var color: Color = Theme.data
    var goal: Double? = nil
    let currentLabel: String
    let format: (Double) -> String
    let tiles: [StatTile]
    /// Zweiter Graph mit eigener Achse rechts (nur Kraftkurve mit eingeschaltetem Volumen).
    var overlay: VolumeOverlay? = nil
}

/// Volumen einer Übung pro Woche als Balken hinter der Kraftkurve. Swift Charts kennt nur eine Y-Skala,
/// deshalb werden die Balken auf den Bereich der linken Achse umgerechnet und rechts eine eigene
/// Beschriftung mit den echten Volumen-Werten gezeichnet.
private struct VolumeOverlay {
    static let opacity = 0.24

    let points: [WeekValue]
    /// Oberes Ende der rechten Achse, ein glatter Wert knapp über dem größten Wochenvolumen.
    let top: Double
    /// Wochen im Zeitraum, für die Balkenbreite.
    let weeks: Int

    init(points: [WeekValue], weeks: Int) {
        self.points = points
        self.weeks = max(weeks, 1)
        top = Self.niceTop((points.map(\.value).max() ?? 0) * 1.05)
    }

    func value(at week: Date) -> Double {
        points.first { $0.weekStart == week }?.value ?? 0
    }

    /// Volumen auf die linke Achse umgerechnet: 0 liegt am unteren Rand, `top` am oberen.
    func position(_ volume: Double, in range: ClosedRange<Double>) -> Double {
        range.lowerBound + volume / top * (range.upperBound - range.lowerBound)
    }

    /// Umkehrung von `position`, für die Beschriftung rechts.
    func volume(at position: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return (position - range.lowerBound) / span * top
    }

    /// Unter einer Tonne in kg, sonst in Tonnen.
    static func text(_ kilos: Double) -> String {
        kilos >= 1000 ? Fmt.tons(kilos) : Fmt.int(Int(kilos.rounded())) + " kg"
    }

    /// Achsen-Beschriftung: Einheit nach dem oberen Ende, damit alle Striche dieselbe Einheit haben.
    /// Tonnen mit bis zu zwei Nachkommastellen, damit z. B. die Mitte von 2,5 t als „1,25 t“ dasteht.
    func axisText(_ kilos: Double) -> String {
        guard top >= 1000 else { return Fmt.int(Int(kilos.rounded())) + " kg" }
        return (kilos / 1000).formatted(.number.precision(.fractionLength(0...2)).locale(AppLanguage.locale)) + " t"
    }

    /// 1, 2, 2,5 oder 5 mal einer Zehnerpotenz, damit die Achse glatte Werte zeigt.
    static func niceTop(_ value: Double) -> Double {
        guard value > 0 else { return 1 }
        let magnitude = pow(10, floor(log10(value)))
        for step in [1.0, 2, 2.5, 5] where step * magnitude >= value {
            return step * magnitude
        }
        return 10 * magnitude
    }
}

// MARK: - Diagramm

private struct SeriesChart: View {
    let metric: SeriesMetric
    let axisFormat: Date.FormatStyle
    let selected: WeekValue?
    @Binding var selectedDate: Date?

    /// Balken ab null (ehrlicher Vergleich der Höhen), Linien eng um die Werte (`ChartScale`).
    private var yRange: ClosedRange<Double> {
        let values = metric.points.map { $0.value / metric.displayScale }
        if metric.bars {
            let top = max(values.max() ?? 0, metric.goal ?? 0)
            return 0...max(top * 1.1, 1)
        }
        return ChartScale.range(values)
    }

    /// Positionen der Striche rechts (0, halb, oben). Leer ohne Volumen.
    private var trailingTicks: [Double] {
        guard let overlay = metric.overlay else { return [] }
        return [0, 0.5, 1].map { overlay.position($0 * overlay.top, in: yRange) }
    }

    /// Balkenbreite nach Zahl der Wochen im Zeitraum, schmal bei vielen Wochen.
    private func barWidth(_ overlay: VolumeOverlay) -> CGFloat {
        CGFloat(max(2, min(14, 180 / Double(overlay.weeks))))
    }

    var body: some View {
        Chart {
            // Volumen zuerst, damit die Kraftkurve darüber liegt.
            if let overlay = metric.overlay {
                ForEach(overlay.points) { point in
                    BarMark(x: .value("Woche", point.weekStart),
                            yStart: .value("Volumen", yRange.lowerBound),
                            yEnd: .value("Volumen", overlay.position(point.value, in: yRange)),
                            width: .fixed(barWidth(overlay)))
                        .foregroundStyle(metric.color.opacity(VolumeOverlay.opacity))
                        .cornerRadius(2)
                        // Die Höhe ist umgerechnet, VoiceOver soll den echten Wert vorlesen.
                        .accessibilityLabel(L("Volumen", "Volume"))
                        .accessibilityValue(VolumeOverlay.text(point.value))
                }
            }
            ForEach(metric.points) { point in
                marks(for: point)
            }
            if let goal = metric.goal {
                RuleMark(y: .value(L("Ziel", "Goal"), goal))
                    .foregroundStyle(Theme.fg.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            if let selected {
                RuleMark(x: .value("Woche", selected.weekStart))
                    .foregroundStyle(Theme.fg.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartYScale(domain: yRange)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(Theme.track)
                AxisValueLabel().foregroundStyle(Theme.muted)
            }
            // Rechte Achse fürs Volumen. Ohne Volumen keine Striche.
            AxisMarks(position: .trailing, values: trailingTicks) { value in
                AxisValueLabel {
                    Text(trailingLabel(value.as(Double.self)))
                }
                .foregroundStyle(Theme.muted)
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: axisFormat).foregroundStyle(Theme.muted)
            }
        }
        .chartXSelection(value: $selectedDate)
        .sensoryFeedback(.selection, trigger: selected?.id)
    }

    private func trailingLabel(_ position: Double?) -> String {
        guard let overlay = metric.overlay, let position else { return "" }
        return overlay.axisText(overlay.volume(at: position, in: yRange))
    }

    @ChartContentBuilder
    private func marks(for point: WeekValue) -> some ChartContent {
        if metric.bars {
            BarMark(x: .value("Woche", point.weekStart, unit: .weekOfYear), y: .value("Wert", point.value / metric.displayScale))
                .foregroundStyle(metric.color)
                .cornerRadius(3)
        } else {
            // Mit Volumen-Balken ohne Fläche, sonst überlagern sich zwei gefüllte Formen.
            AreaMark(x: .value("Woche", point.weekStart),
                     yStart: .value("Wert", yRange.lowerBound),
                     yEnd: .value("Wert", ChartScale.lift(point.value / metric.displayScale, in: yRange)))
                .foregroundStyle(LinearGradient(colors: [metric.color.opacity(metric.overlay == nil ? 0.25 : 0), metric.color.opacity(metric.overlay == nil ? 0.02 : 0)], startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
            LineMark(x: .value("Woche", point.weekStart), y: .value("Wert", ChartScale.lift(point.value / metric.displayScale, in: yRange)))
                .foregroundStyle(metric.color)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)
            PointMark(x: .value("Woche", point.weekStart), y: .value("Wert", ChartScale.lift(point.value / metric.displayScale, in: yRange)))
                .foregroundStyle(metric.color)
                .symbolSize(point.id == selected?.id ? 90 : (metric.points.count > 30 ? 0 : 18))
        }
    }
}
