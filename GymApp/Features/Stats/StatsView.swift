//
//  StatsView.swift
//
//  Tab „Statistik“ (Lab-Stil): Kraftkurve je Übung als Hauptkarte, Volumen und Kennzahlen als Raster,
//  Trainingskalender, Muskelbalance, Volumen und Kraft und Plateau-Hinweis. Der Zeitraum-Schalter gilt für Volumen und Kraftkurve.
//

import SwiftUI
import SwiftData
import Charts

/// Statistik-Tab (Lab-Stil): Kennzahlen, Volumen, Kraftkurve, Kalender, Muskelbalance, Plateau-Hinweis.
struct StatsView: View {
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    /// Zeitraum für Volumen und Kraftkurve in Wochen. 0 = alles seit dem ersten Training.
    @State private var rangeWeeks = 12
    @State private var selectedExercise: String?
    @State private var paywallFeature: ProFeature?

    private let muscleTarget = 10

    var body: some View {
        let engine = ProgressCache.shared.engine(workouts: workouts, weeklyGoal: weeklyGoal)
        let tracked = engine.trackedExercises
        let exercise = selectedExercise ?? tracked.first

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(L("Statistik", "Stats"))
                                .font(AppFont.title(32))
                                .foregroundStyle(Theme.fg)
                            Spacer()
                            Picker(L("Zeitraum", "Range"), selection: $rangeWeeks) {
                                Text("4 W").tag(4)
                                Text("12 W").tag(12)
                                Text(L("1 J", "1 Y")).tag(52)
                                Text(L("Alle", "All")).tag(0)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 204)
                        }

                        if workouts.isEmpty {
                            emptyState
                        } else {
                            // Aufbau (Joshi, 02.11.2026: nicht jede Kachel gleich): Kraftkurve als Hauptkarte,
                            // Plateau direkt darunter, weil es dieselbe Kurve betrifft, dann Volumen hoch neben zwei
                            // kleinen Kennzahlen, der Kalender ohne Karte, zum Schluss die Muskel-Auswertungen.
                            if let exercise {
                                strengthCard(engine: engine, tracked: tracked, exercise: exercise)
                            }
                            if let plateau = engine.plateau {
                                plateauCard(plateau)
                            }
                            bentoRow(engine: engine)
                            heatmapCard(engine: engine)
                                .padding(.vertical, 6)
                            muscleCard(engine: engine)
                            volumeStrengthCard(engine: engine)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .tabContentEntrance()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .proPaywall($paywallFeature)
    }

    // MARK: Zeitraum

    /// Wochen für Volumen und Kraftkurve. „Alle“ reicht bis zur Woche des ersten Trainings zurück.
    private func weekCount(_ engine: ProgressEngine) -> Int {
        rangeWeeks == 0 ? engine.weeksSinceFirstWorkout : rangeWeeks
    }

    /// Ab mehr als 12 Wochen Monat und Jahr an der Zeitachse, sonst Tag und Monat.
    private var axisFormat: Date.FormatStyle {
        rangeWeeks == 0 || rangeWeeks > 12
            ? Date.FormatStyle().month(.abbreviated).year(.twoDigits)
            : Date.FormatStyle().day().month(.abbreviated)
    }

    // MARK: Leer

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Theme.teal)
            Text(L("Noch keine Daten", "No data yet"))
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(Theme.fg)
            Text(L("Nach deinem ersten Training siehst du hier Kraftkurven, Kalender und Muskelbalance.", "After your first workout you will see strength curves, calendar and muscle balance here."))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 24)
    }

    // MARK: Kennzahlen

    /// Volumen als hohe Kachel links, rechts zwei kleine Kennzahlen übereinander, beide Seiten gleich hoch.
    private func bentoRow(engine: ProgressEngine) -> some View {
        let pastWeeks = engine.weeksBack(5).dropLast()
        let avgTrainings = Double(pastWeeks.map { engine.sessions(inWeekOf: $0).count }.reduce(0, +)) / Double(max(pastWeeks.count, 1))
        return HStack(alignment: .top, spacing: 8) {
            volumeCard(engine: engine)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: 8) {
                kpi(title: L("Trainings / Woche", "Workouts / week"), value: Fmt.decimal(avgTrainings), note: L("Ø 4 Wochen", "avg. 4 weeks"), good: true)
                    .frame(maxHeight: .infinity)
                kpi(title: L("Rekorde im Monat", "Records this month"), value: "\(engine.recordsThisMonth)", note: L("\(engine.recordsThisWeek) diese Woche", "\(engine.recordsThisWeek) this week"), good: true)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 128)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func kpi(title: String, value: String, note: String?, good: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(AppFont.number(26))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let note {
                Text(note)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(good ? Theme.good : Theme.goldInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(radius: 18, padding: 12)
        .accessibilityElement(children: .combine)
    }

    // MARK: Volumen

    /// Wochenvolumen über den gewählten Zeitraum. Vom Dashboard hierher verschoben,
    /// weil Volumen eine Analyse ist und kein Wochenziel.
    private func volumeCard(engine: ProgressEngine) -> some View {
        let weeks = engine.weeklyVolumes(weeks: weekCount(engine))
        let trend = engine.volumeTrend
        return VStack(alignment: .leading, spacing: 4) {
            Text(L("Volumen diese Woche", "Volume this week"))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.tons(engine.volumeThisWeek))
                    .font(AppFont.number(30))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let trend {
                    Text((trend >= 0 ? "▲ " : "▼ ") + Fmt.percent(abs(trend)))
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(trend >= 0 ? Theme.good : Theme.goldInk)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Chart(weeks) { week in
                AreaMark(x: .value("Woche", week.weekStart), y: .value("Volumen", week.value / 1000))
                    .foregroundStyle(LinearGradient(colors: [Theme.teal.opacity(0.28), Theme.teal.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .interpolationMethod(.catmullRom)
                LineMark(x: .value("Woche", week.weekStart), y: .value("Volumen", week.value / 1000))
                    .foregroundStyle(Theme.teal)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 2)) { _ in
                    AxisValueLabel(format: axisFormat).foregroundStyle(Theme.muted)
                }
            }
            .frame(height: 84)
        }
        // Vor der Karte, damit die Fläche auf die Höhe der beiden kleinen Kacheln daneben wächst.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassCard(radius: 22, padding: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Volumen diese Woche \(Fmt.tons(engine.volumeThisWeek))", "Volume this week \(Fmt.tons(engine.volumeThisWeek))"))
        .accessibilityValue(rangeWeeks == 0
            ? L("Diagramm seit dem ersten Training", "Chart since your first workout")
            : L("Diagramm der letzten \(rangeWeeks) Wochen", "Chart of the last \(rangeWeeks) weeks"))
    }

    // MARK: Kraftkurve

    private func strengthCard(engine: ProgressEngine, tracked: [String], exercise: String) -> some View {
        let series = engine.e1RMSeries(exercise: exercise, weeks: weekCount(engine))
        let last = series.last?.value ?? 0
        let first = series.first?.value ?? 0
        let diff = last - first
        // Gleiche Schwelle und Formulierung wie die Kraftkurve auf dem Dashboard (Q3 aus dem Code-Review).
        // Vorher stand bei sinkender Kurve „± 0 kg“, das Dashboard zeigte aber „−3 kg“.
        let rising = diff >= 0.5
        let falling = diff <= -0.5
        let trendText = rising ? "+" + Fmt.kg(diff) + " kg" : (falling ? "−" + Fmt.kg(abs(diff)) + " kg" : L("stabil", "steady"))

        return VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(tracked.prefix(8), id: \.self) { name in
                        FilterChip(title: Names.show(name), selected: name == exercise, selectedFill: Theme.teal) {
                            selectedExercise = name
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("Geschätztes Maximum (e1RM)", "Estimated max (e1RM)"))
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                    Text("\(Fmt.kg(last)) kg")
                        .font(AppFont.number(48))
                        .foregroundStyle(Theme.fg)
                }
                Spacer()
                if series.count > 1 {
                    Text(trendText)
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(rising ? Theme.good : Theme.goldInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(rising ? Theme.goodSoft : Theme.goldSoft))
                }
            }

            if series.isEmpty {
                Text(L("Für diesen Zeitraum gibt es noch keine Sätze mit Gewicht.", "No weighted sets in this range yet."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart(series) { point in
                    AreaMark(x: .value("Woche", point.weekStart), y: .value("e1RM", point.value))
                        .foregroundStyle(LinearGradient(colors: [Theme.teal.opacity(0.25), Theme.teal.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Woche", point.weekStart), y: .value("e1RM", point.value))
                        .foregroundStyle(Theme.teal)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Woche", point.weekStart), y: .value("e1RM", point.value))
                        .foregroundStyle(Theme.teal)
                        .symbolSize(point.id == series.last?.id ? 70 : 18)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                        AxisGridLine().foregroundStyle(Theme.track)
                        AxisValueLabel().foregroundStyle(Theme.muted)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisValueLabel(format: axisFormat).foregroundStyle(Theme.muted)
                    }
                }
                .frame(height: 190)
                .accessibilityLabel(L("Kraftkurve \(Names.show(exercise)), aktuell \(Fmt.kg(last)) Kilogramm", "Strength curve \(Names.show(exercise)), currently \(Fmt.kg(last)) kilograms"))
            }
        }
        // Hauptkarte: größer und runder als alle anderen Kacheln.
        .glassCard(radius: 30, padding: 18)
    }

    // MARK: Kalender

    private func heatmapCard(engine: ProgressEngine) -> some View {
        let weeks = 12
        let levels = engine.dayLevels(weeks: weeks)
        let trainedDays = levels.flatMap { $0 }.filter { $0 > 0 }.count
        let colors: [Color] = [Theme.track, Theme.ember.opacity(0.32), Theme.ember.opacity(0.62), Theme.ember]

        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Trainingstage · 12 Wochen", "Training days · 12 weeks"), detail: L("\(trainedDays) Tage", "\(trainedDays) days"))
            HStack(spacing: 4) {
                ForEach(0..<levels.count, id: \.self) { week in
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { day in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(colors[min(levels[week][day], 3)])
                                .frame(height: 18)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(L("Trainingskalender: \(trainedDays) Trainingstage in 12 Wochen", "Training calendar: \(trainedDays) training days in 12 weeks"))
            HStack(spacing: 4) {
                Text(L("weniger", "less"))
                ForEach(0..<4, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3).fill(colors[i]).frame(width: 12, height: 12)
                }
                Text(L("mehr", "more"))
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        // Ohne Karte, direkt auf dem Hintergrund: bricht die Reihe der Kacheln auf.
        .padding(.horizontal, 4)
    }

    // MARK: Muskelbalance

    private func muscleCard(engine: ProgressEngine) -> some View {
        let sets = engine.muscleSetsThisWeek
        let maxScale = Double(max(16, sets.values.max() ?? 0))

        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L("Muskelbalance", "Muscle balance"), detail: L("Arbeitssätze diese Woche · Ziel \(muscleTarget)", "Working sets this week · goal \(muscleTarget)"))
            ForEach(SeedData.muscles, id: \.self) { muscle in
                let count = sets[muscle] ?? 0
                let status = muscleStatus(count)
                HStack(spacing: 8) {
                    Text(Names.show(muscle))
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 78, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.track)
                            Capsule()
                                .fill(status.color)
                                .frame(width: max(0, geo.size.width * Double(count) / maxScale))
                            Rectangle()
                                .fill(Theme.fg)
                                .frame(width: 2, height: 18)
                                .offset(x: geo.size.width * Double(muscleTarget) / maxScale - 1)
                        }
                    }
                    .frame(height: 10)
                    Text("\(count)")
                        .font(.system(size: 14, weight: .heavy))
                        .monospacedDigit()
                        .frame(width: 26, alignment: .trailing)
                    Text(status.label)
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(status.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(status.soft))
                        .frame(width: 76, alignment: .trailing)
                }
                .foregroundStyle(Theme.fg)
                .accessibilityElement(children: .combine)
            }
        }
        .glassCard(padding: 14)
    }

    private func muscleStatus(_ count: Int) -> (label: String, color: Color, soft: Color, ink: Color) {
        if count >= muscleTarget { return (L("im Ziel", "on target"), Theme.teal, Theme.goodSoft, Theme.good) }
        if count >= muscleTarget - 2 { return (L("knapp", "close"), Theme.violet, Theme.track, Theme.fg) }
        return (L("zu wenig", "too little"), Theme.gold, Theme.goldSoft, Theme.goldInk)
    }

    // MARK: Volumen und Kraft

    /// Folgt dem Zeitraum-Schalter, aber nie unter 12 Wochen (bei „4 W“ also 12). Die Hinweise rechnen immer mit 12.
    private func volumeStrengthCard(engine: ProgressEngine) -> some View {
        let weeks = max(VolumeStrength.weeks, weekCount(engine))
        let rows = engine.volumeStrength(weeks: weeks)
        let hintRows = weeks == VolumeStrength.weeks ? rows : engine.volumeStrength()
        return VolumeStrengthCard(rows: rows, weeks: weeks, hintRows: hintRows, onLocked: { paywallFeature = .coach })
    }

    // MARK: Plateau

    private func plateauCard(_ plateau: Plateau) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "chart.line.flattrend.xyaxis")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Color(red: 0.16, green: 0.10, blue: 0))
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.gold))
            VStack(alignment: .leading, spacing: 2) {
                Text(L("\(Names.show(plateau.exercise)) stagniert seit \(plateau.weeks) Wochen", "\(Names.show(plateau.exercise)) has stalled for \(plateau.weeks) weeks"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                // Vorher stand hier „eine leichtere Woche mit 10 % weniger Gewicht hilft oft“. Raus (Joshi, 02.11.2026),
                // dafür gibt es keinen Studienbeleg. Was helfen kann, zeigt „Volumen und Kraft“ darüber.
                Text(L("Dein e1RM liegt konstant bei \(Fmt.kg(plateau.value)) kg. Unter „Volumen und Kraft“ siehst du, ob Sätze oder Trainingstage fehlen.", "Your e1RM is stuck at \(Fmt.kg(plateau.value)) kg. “Volume and strength” shows whether sets or training days are missing."))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.goldInk)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.goldSoft))
    }
}
