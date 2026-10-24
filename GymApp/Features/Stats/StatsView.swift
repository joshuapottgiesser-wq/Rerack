import SwiftUI
import SwiftData
import Charts

/// Statistik-Tab (Lab-Stil): Kraftkurve, Kalender, Muskelbalance, Plateau-Hinweis.
struct StatsView: View {
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }, sort: \Workout.startedAt)
    private var workouts: [Workout]
    @AppStorage("weeklyGoal") private var weeklyGoal = 3

    @State private var rangeWeeks = 12
    @State private var selectedExercise: String?

    private let muscleTarget = 10

    var body: some View {
        let engine = ProgressEngine(workouts: workouts, weeklyGoal: weeklyGoal)
        let tracked = engine.trackedExercises
        let exercise = selectedExercise ?? tracked.first

        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Statistik")
                                .font(AppFont.title(32))
                                .foregroundStyle(Theme.fg)
                            Spacer()
                            Picker("Zeitraum", selection: $rangeWeeks) {
                                Text("4 W").tag(4)
                                Text("12 W").tag(12)
                                Text("1 J").tag(52)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 168)
                        }

                        if workouts.isEmpty {
                            emptyState
                        } else {
                            kpiRow(engine: engine)
                            if let exercise {
                                strengthCard(engine: engine, tracked: tracked, exercise: exercise)
                            }
                            heatmapCard(engine: engine)
                            muscleCard(engine: engine)
                            if let plateau = engine.plateau {
                                plateauCard(plateau)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Leer

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Theme.teal)
            Text("Noch keine Daten")
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(Theme.fg)
            Text("Nach deinem ersten Training siehst du hier Kraftkurven, Kalender und Muskelbalance.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .glassCard(padding: 24)
    }

    // MARK: Kennzahlen

    private func kpiRow(engine: ProgressEngine) -> some View {
        let pastWeeks = engine.weeksBack(5).dropLast()
        let avgTrainings = Double(pastWeeks.map { engine.sessions(inWeekOf: $0).count }.reduce(0, +)) / Double(max(pastWeeks.count, 1))
        return HStack(spacing: 8) {
            kpi(title: "Volumen / Woche", value: Fmt.tons(engine.volumeThisWeek), note: engine.volumeTrend.map { ($0 >= 0 ? "▲ " : "▼ ") + Fmt.percent(abs($0)) }, good: (engine.volumeTrend ?? 0) >= 0)
            kpi(title: "Trainings / Woche", value: avgTrainings.formatted(.number.precision(.fractionLength(1))), note: "Ø 4 Wochen", good: true)
            kpi(title: "Rekorde im Monat", value: "\(engine.recordsThisMonth)", note: "\(engine.recordsThisWeek) diese Woche", good: true)
        }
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(radius: 18, padding: 12)
    }

    // MARK: Kraftkurve

    private func strengthCard(engine: ProgressEngine, tracked: [String], exercise: String) -> some View {
        let series = engine.e1RMSeries(exercise: exercise, weeks: rangeWeeks)
        let last = series.last?.value ?? 0
        let first = series.first?.value ?? 0
        let diff = last - first
        let flat = diff < 1

        return VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(tracked.prefix(8), id: \.self) { name in
                        FilterChip(title: name, selected: name == exercise, selectedFill: Theme.teal) {
                            selectedExercise = name
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Geschätztes Maximum (e1RM)")
                        .font(AppFont.label)
                        .foregroundStyle(Theme.muted)
                    Text("\(Fmt.kg(last)) kg")
                        .font(AppFont.number(40))
                        .foregroundStyle(Theme.fg)
                }
                Spacer()
                if series.count > 1 {
                    Text((flat ? "± " : "+") + Fmt.kg(max(diff, 0)) + " kg")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(flat ? Theme.goldInk : Theme.good)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(flat ? Theme.goldSoft : Theme.goodSoft))
                }
            }

            if series.isEmpty {
                Text("Für diesen Zeitraum gibt es noch keine Sätze mit Gewicht.")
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
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated)).foregroundStyle(Theme.muted)
                    }
                }
                .frame(height: 170)
                .accessibilityLabel("Kraftkurve \(exercise), aktuell \(Fmt.kg(last)) Kilogramm")
            }
        }
        .glassCard(padding: 14)
    }

    // MARK: Kalender

    private func heatmapCard(engine: ProgressEngine) -> some View {
        let weeks = 12
        let levels = engine.dayLevels(weeks: weeks)
        let trainedDays = levels.flatMap { $0 }.filter { $0 > 0 }.count
        let colors: [Color] = [Theme.track, Theme.ember.opacity(0.32), Theme.ember.opacity(0.62), Theme.ember]

        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Trainingstage · 12 Wochen", detail: "\(trainedDays) Tage")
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
            .accessibilityLabel("Trainingskalender: \(trainedDays) Trainingstage in 12 Wochen")
            HStack(spacing: 4) {
                Text("weniger")
                ForEach(0..<4, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3).fill(colors[i]).frame(width: 12, height: 12)
                }
                Text("mehr")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .glassCard(padding: 14)
    }

    // MARK: Muskelbalance

    private func muscleCard(engine: ProgressEngine) -> some View {
        let sets = engine.muscleSetsThisWeek
        let maxScale = Double(max(16, sets.values.max() ?? 0))

        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Muskelbalance", detail: "Sätze diese Woche · Ziel \(muscleTarget)")
            ForEach(SeedData.muscles, id: \.self) { muscle in
                let count = sets[muscle] ?? 0
                let status = muscleStatus(count)
                HStack(spacing: 8) {
                    Text(muscle)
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
        if count >= muscleTarget { return ("im Ziel", Theme.teal, Theme.goodSoft, Theme.good) }
        if count >= muscleTarget - 2 { return ("knapp", Theme.violet, Theme.track, Theme.fg) }
        return ("zu wenig", Theme.gold, Theme.goldSoft, Theme.goldInk)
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
                Text("\(plateau.exercise) stagniert seit \(plateau.weeks) Wochen")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text("Dein e1RM liegt konstant bei \(Fmt.kg(plateau.value)) kg. Eine leichtere Woche mit 10 % weniger Gewicht hilft oft beim nächsten Sprung.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.goldInk)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.goldSoft))
    }
}
