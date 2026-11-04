//
//  OnboardingView.swift
//
//  Startbildschirm beim allerersten Öffnen (Joshi, 27.10.2026). Vier kurze Schritte:
//  1. Worum es geht (Erscheinen zählt, Wochenziel statt Tagesserie, Pausen werden verziehen).
//  2. Name für die Begrüßung im Heute-Tab (freiwillig, seit 02.11.2026).
//  3. Eigenes Wochenziel festlegen.
//  4. Optional den Verlauf aus Strong mitnehmen.
//  Spielerisch ab dem ersten Schritt (Joshi, 27.10.2026): Nach dem Wochenziel ploppt „+50 XP“ auf,
//  am Ende das Abzeichen „Angekommen“ (`BadgePopView`). Die XP sind echte Startschritte (`StarterStep`),
//  damit niemand bei 0 XP anfängt. Jeder Schritt zählt nur einmal.
//  Erscheint nur, solange `onboardingDone` nicht gesetzt ist und es noch keine Trainings gibt
//  (siehe `RootView`). Über die Einstellungen lässt er sich jederzeit noch einmal ansehen.
//

import SwiftUI
import SwiftData

struct OnboardingView: View {
    /// Wird nach dem letzten Schritt aufgerufen. Wer den Bildschirm zeigt, schließt ihn dann.
    var onFinish: () -> Void

    @AppStorage("weeklyGoal") private var weeklyGoal = 3
    @AppStorage(OnboardingView.doneKey) private var onboardingDone = false
    @AppStorage(UserProfile.nameKey) private var userName = ""
    @FocusState private var nameFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Query(filter: #Predicate<Workout> { $0.finishedAt != nil }) private var finished: [Workout]

    @State private var step = 0
    /// Richtung der letzten Bewegung, damit der Übergang beim Zurückgehen andersherum läuft.
    @State private var forward = true
    /// XP für das Wochenziel, gerade frisch verdient. Zeigt kurz „+50 XP“ im nächsten Schritt.
    @State private var goalReward: Int?
    /// Abzeichen „Angekommen“ am Ende. `xp` ist `nil`, wenn es schon früher verdient wurde.
    @State private var showArrived = false
    @State private var arrivedXP: Int?
    /// Lässt die „+50 XP“-Kapsel kurz nach dem Wechsel auf Schritt 3 aufploppen.
    @State private var showGoalPill = false
    /// Wochenziel, solange man im Schritt noch auf Plus und Minus tippt. Erst beim Verlassen des Schritts
    /// wird es gespeichert (Joshi, 04.11.2026: Das Zählen ruckelte stark). Jede Änderung an `weeklyGoal`
    /// lässt Heute, Statistik und Erfolge hinter der Einführung den ganzen XP-Verlauf neu berechnen,
    /// weil das Wochenziel im Schlüssel von `ProgressCache` steckt.
    @State private var goalDraft: Int

    static let doneKey = "onboardingDone"
    private let stepCount = 4
    private let nameStepIndex = 1
    private let goalStepIndex = 2

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
        let stored = UserDefaults.standard.object(forKey: "weeklyGoal") as? Int ?? 3
        _goalDraft = State(initialValue: min(7, max(1, stored)))
    }

    private var displayName: String { UserProfile.display(userName) }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                VStack(alignment: .leading, spacing: 0) {
                    topBar
                        .padding(.horizontal, 16)
                        .padding(.top, 8)

                    ScrollView {
                        Group {
                            switch step {
                            case 0: conceptStep
                            case nameStepIndex: nameStep
                            case goalStepIndex: goalStep
                            default: importStep
                            }
                        }
                        .id(step)
                        .transition(stepTransition)
                        .padding(.horizontal, 20)
                        .padding(.top, 24)
                        .padding(.bottom, 24)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .safeAreaInset(edge: .bottom) {
                primaryButton
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
            .toolbar(.hidden, for: .navigationBar)
            .overlay {
                if showArrived {
                    BadgePopView(
                        symbol: "flag.checkered",
                        title: L("Angekommen", "Arrived"),
                        subtitle: displayName.isEmpty
                            ? L("Dein erstes Abzeichen. Du startest nicht bei null.", "Your first badge. You’re not starting from zero.")
                            : L("Dein erstes Abzeichen, \(displayName). Du startest nicht bei null.", "Your first badge, \(displayName). You’re not starting from zero."),
                        xp: arrivedXP,
                        buttonTitle: L("Zum Training", "Let’s train")
                    ) {
                        onFinish()
                    }
                    .transition(.opacity)
                }
            }
        }
        .tint(Theme.ember)
    }

    // MARK: Rahmen

    private var topBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button {
                    go(to: step - 1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(IconCircleButtonStyle())
                .accessibilityLabel(L("Zurück", "Back"))
            } else {
                Color.clear.frame(width: 44, height: 44)
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(0..<stepCount, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? Theme.ember : Theme.trackStrong)
                        .frame(width: index == step ? 22 : 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("Schritt \(step + 1) von \(stepCount)", "Step \(step + 1) of \(stepCount)"))

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
        .animation(reduceMotion ? nil : .snappy, value: step)
    }

    private var stepTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private var primaryButton: some View {
        Button {
            if step < stepCount - 1 {
                // Wochenziel bestätigt: erster echter Fortschritt.
                if step == goalStepIndex, StarterStep.goal.complete() {
                    goalReward = StarterStep.goal.xp
                    Haptics.success()
                }
                go(to: step + 1)
            } else {
                finish()
            }
        } label: {
            HStack {
                Text(primaryTitle)
                Spacer(minLength: 8)
                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .heavy))
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.onAccent.opacity(0.16)))
                    .accessibilityHidden(true)
            }
            .padding(.leading, 22)
            .padding(.trailing, 8)
        }
        .buttonStyle(ChunkyButtonStyle())
    }

    private var primaryTitle: String {
        if step == stepCount - 1 { return L("Los geht’s", "Let’s go") }
        if step == nameStepIndex, displayName.isEmpty { return L("Ohne Namen weiter", "Continue without a name") }
        return L("Weiter", "Continue")
    }

    private func go(to newStep: Int) {
        nameFocused = false
        if step == goalStepIndex { saveGoal() }
        forward = newStep > step
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.3)) {
            step = newStep
        }
    }

    /// Letzter Schritt: Einführung abhaken und das Abzeichen „Angekommen“ aufploppen lassen.
    /// Geschlossen wird erst über den Knopf im Abzeichen.
    private func finish() {
        saveGoal()
        onboardingDone = true
        let isNew = StarterStep.intro.complete()
        arrivedXP = isNew ? StarterStep.intro.xp : nil
        withAnimation(.easeOut(duration: 0.2)) {
            showArrived = true
        }
    }

    // MARK: Schritt 1: Worum es geht

    /// Stimmungsbild über der Begrüßung (Higgsfield, 02.11.2026). Dunkel läuft es randlos in das OLED-Schwarz aus,
    /// hell steht es als Karte, weil ein dunkles Foto auf hellem Grund nicht sauber ausläuft.
    @ViewBuilder
    private var heroImage: some View {
        let image = Image("onboarding-hero")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
        if colorScheme == .dark {
            image
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black, location: 0.15),
                            .init(color: .black, location: 0.6),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .padding(.horizontal, -20)
                .padding(.top, -24)
        } else {
            image
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private var conceptStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            heroImage

            VStack(alignment: .leading, spacing: 8) {
                Text(L("Von Liftern für Lifter", "By lifters, for lifters"))
                    .font(.system(size: 13, weight: .heavy))
                    .tracking(0.8)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ember)
                Text(L("Schön, dass du da bist.", "Glad you’re here."))
                    .font(AppFont.title(32))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Diese App hilft dir, im Gym dranzubleiben. Nicht mit Druck, sondern mit Fortschritt, den du siehst.",
                       "This app helps you stick with the gym. Not with pressure, but with progress you can see."))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 10) {
                conceptRow(
                    symbol: "figure.strengthtraining.traditional",
                    color: Theme.ember,
                    soft: Theme.emberSoft,
                    title: L("Erscheinen zählt", "Showing up counts"),
                    text: L("Jedes Training ab \(XP.minSetsForWorkout) Sätzen bringt XP. Wie viel du hebst, ist dafür egal.",
                            "Every workout with \(XP.minSetsForWorkout)+ sets earns XP. How much you lift doesn’t matter for that.")
                )
                conceptRow(
                    symbol: "calendar",
                    color: Theme.data,
                    soft: Theme.dataSoft,
                    title: L("Wochenziel statt Tagesserie", "Weekly goal, not daily streaks"),
                    text: L("Du legst fest, wie oft du pro Woche trainierst. Ruhetage machen nichts kaputt.",
                            "You decide how often you train per week. Rest days never break anything.")
                )
                conceptRow(
                    symbol: "arrow.uturn.backward",
                    color: Theme.goldInk,
                    soft: Theme.goldSoft,
                    title: L("Pausen werden verziehen", "Breaks are forgiven"),
                    text: L("Nach einer längeren Pause greift dein Muscle Memory: Mit doppelten XP holst du dein altes Level schnell zurück.",
                            "After a longer break your muscle memory kicks in: double XP win your old level back fast.")
                )
            }
        }
    }

    private func conceptRow(symbol: String, color: Color, soft: Color, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(soft))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 14)
        .accessibilityElement(children: .combine)
    }

    // MARK: Schritt 2: Name

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Wie sollen wir dich nennen?", "What should we call you?"))
                    .font(AppFont.title(30))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Dein Name begrüßt dich auf dem Startbildschirm. Er bleibt auf deinem iPhone, du kannst ihn auch weglassen.",
                       "Your name greets you on the home screen. It stays on your iPhone, and you can leave it out."))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TextField(L("Dein Name", "Your name"), text: $userName)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.fg)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($nameFocused)
                .frame(minHeight: 44)
                .onChange(of: userName) { _, new in
                    let limited = UserProfile.limited(new)
                    if limited != new { userName = limited }
                }
                .onSubmit { go(to: goalStepIndex) }
                .glassCard(padding: 14)
        }
        .task {
            // Tastatur erst öffnen, wenn der Schritt hereingeglitten ist.
            guard displayName.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(350))
            if step == nameStepIndex { nameFocused = true }
        }
    }

    // MARK: Schritt 3: Wochenziel

    private var goalStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text(displayName.isEmpty
                     ? L("Wie oft willst du pro Woche trainieren?", "How often do you want to train per week?")
                     : L("\(displayName), wie oft willst du pro Woche trainieren?", "\(displayName), how often do you want to train per week?"))
                    .font(AppFont.title(30))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Nimm ein Ziel, das du auch in stressigen Wochen schaffst. Du kannst es jederzeit in den Einstellungen ändern.",
                       "Pick a goal you can hit even in busy weeks. You can change it anytime in Settings."))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Eigene kleine Ansicht: Ein Tipp zeichnet nur sie neu, nicht die ganze Einführung.
            WeeklyGoalPicker(goal: $goalDraft)

            Label(L("Schaffst du dein Ziel, gibt es \(XP.weeklyGoal) XP extra und deine Serie wächst um eine Woche.",
                    "Hit your goal and you get \(XP.weeklyGoal) bonus XP and your streak grows by one week."),
                  systemImage: "flame.fill")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Schreibt das Wochenziel nur, wenn es sich geändert hat. So rechnen die Ansichten dahinter höchstens einmal neu.
    private func saveGoal() {
        if weeklyGoal != goalDraft { weeklyGoal = goalDraft }
    }

    // MARK: Schritt 4: Strong-Import

    private var importStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let goalReward, showGoalPill {
                // Kleine Belohnung fürs Wochenziel, ploppt beim Wechsel auf diesen Schritt auf.
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.good)
                    Text(L("Wochenziel steht", "Weekly goal set"))
                        .foregroundStyle(Theme.fg)
                    Text("+\(goalReward) XP")
                        .foregroundStyle(Theme.xp)
                }
                .font(.system(size: 15, weight: .heavy))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Capsule().fill(Theme.xpSoft))
                .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
                .accessibilityElement(children: .combine)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(L("Verlauf mitnehmen?", "Bring your history?"))
                    .font(AppFont.title(30))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Du hast bisher mit Strong getrackt? Dann nimm deinen ganzen Verlauf über den CSV-Export mit. Rekorde, Level und Serie werden daraus berechnet. Das geht auch später in den Einstellungen.",
                       "Tracked with Strong so far? Bring your whole history via its CSV export. Records, level and streak are calculated from it. You can also do this later in Settings."))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if finished.isEmpty {
                NavigationLink {
                    StrongImportView()
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(Theme.xp)
                            .frame(width: 44, height: 44)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.xpSoft))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L("Strong-Export importieren", "Import Strong export"))
                                .font(.system(size: 16, weight: .heavy))
                                .foregroundStyle(Theme.fg)
                            Text(L("Dauert etwa eine Minute", "Takes about a minute"))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glassCard(padding: 14)

                Text(L("Kein Strong? Dann tipp einfach auf „Los geht’s“.",
                       "No Strong? Just tap “Let’s go”."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label(finished.count == 1
                      ? L("1 Training ist schon da.", "1 workout is already here.")
                      : L("\(finished.count) Trainings sind schon da.", "\(finished.count) workouts are already here."),
                      systemImage: "checkmark.circle.fill")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.good)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.goodSoft))
            }

            Label(L("Alles bleibt auf deinem iPhone. Es gibt kein Konto.", "Everything stays on your iPhone. There’s no account."),
                  systemImage: "lock.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.muted)
        }
        .task {
            // Kurz warten, bis der Schritt hereingeglitten ist, dann die Belohnung aufploppen lassen.
            guard goalReward != nil, !showGoalPill else { return }
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.55)) {
                showGoalPill = true
            }
        }
    }
}

// MARK: - Wochenziel-Auswahl

/// Plus, Minus, große Zahl und Einordnung. Bewusst eine eigene Ansicht (Joshi, 04.11.2026: Plus und Minus
/// reagierten verzögert): Die Einführung liest `goalDraft` nicht selbst, deshalb zeichnet ein Tipp nur diese
/// Karte neu. Die Knöpfe nutzen Glas ohne `interactive()`, dessen eigene Berührungsgeste mit dem Tippen
/// konkurrieren kann, und eine kurze Animation, damit die Zahl auch bei schnellem Tippen sofort mitkommt.
private struct WeeklyGoalPicker: View {
    @Binding var goal: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 20) {
                stepButton(symbol: "minus", label: L("Weniger", "Fewer"), enabled: goal > 1) { change(by: -1) }

                VStack(spacing: 0) {
                    Text("\(goal)")
                        .font(AppFont.number(96))
                        .foregroundStyle(Theme.fg)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(goal)))
                    Text(goal == 1 ? L("Training pro Woche", "workout per week") : L("Trainings pro Woche", "workouts per week"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .frame(minWidth: 150)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L("Wochenziel", "Weekly goal"))
                .accessibilityValue(goal == 1 ? L("1 Training pro Woche", "1 workout per week") : L("\(goal) Trainings pro Woche", "\(goal) workouts per week"))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: change(by: 1)
                    case .decrement: change(by: -1)
                    @unknown default: break
                    }
                }

                stepButton(symbol: "plus", label: L("Mehr", "More"), enabled: goal < 7) { change(by: 1) }
            }
            .frame(maxWidth: .infinity)

            Text(Self.hint(for: goal))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard(padding: 18)
        .sensoryFeedback(.selection, trigger: goal)
    }

    private func stepButton(symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
        }
        .buttonStyle(GoalStepButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private func change(by delta: Int) {
        let next = min(7, max(1, goal + delta))
        guard next != goal else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
            goal = next
        }
    }

    /// Einordnung des Wochenziels mit einem passenden Aufbau. Faustregel dahinter: jede Muskelgruppe
    /// etwa zweimal pro Woche. Die genannten Vorlagen liegen unter „Training starten“ (`SeedData.templates`).
    static func hint(for goal: Int) -> String {
        switch goal {
        case 1:
            return L("Ein guter Anfang. Mach daraus ein Ganzkörper-Training, dann ist jeder Muskel dabei. Aus 1 werden oft schnell 2.",
                     "A good start. Make it a full-body session so every muscle gets work. One often turns into two.")
        case 2:
            return L("Perfekt für Full Body: zweimal Ganzkörper, jeder Muskel zweimal pro Woche. Dafür gibt es die Vorlagen Ganzkörper A und B.",
                     "Perfect for full body: two full-body sessions, every muscle twice a week. Templates Full Body A and B are made for it.")
        case 3:
            return L("Hier kannst du schon aufteilen. Versuch trotzdem, jede Muskelgruppe zweimal pro Woche zu treffen, z. B. Oberkörper, Unterkörper und einmal Ganzkörper.",
                     "Now you can split things up. Still try to hit every muscle group twice a week, e.g. upper, lower and one full-body day.")
        case 4:
            return L("Zeit für Upper/Lower: zweimal Oberkörper, zweimal Unterkörper. Die passenden Vorlagen findest du unter „Training starten“.",
                     "Time for upper/lower: two upper and two lower days. You’ll find matching templates under “Start workout”.")
        case 5:
            return L("Ambitioniert. Plane deine Ruhetage bewusst ein, denn Muskeln wachsen in der Pause, nicht im Gym.",
                     "Ambitious. Plan your rest days on purpose: muscles grow during recovery, not in the gym.")
        default:
            return L("Sehr viel. Hör auf deinen Körper, Erholung gehört genauso zum Training wie die Sätze.",
                     "That’s a lot. Listen to your body, recovery is as much part of training as the sets.")
        }
    }
}

/// Runder Knopf wie `IconCircleButtonStyle`, nur mit ruhigem Glas (ohne `interactive()`) und schneller Rückmeldung.
private struct GoalStepButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(Theme.fg)
            .frame(width: 56, height: 56)
            .liquidGlass(in: Circle())
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.15, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
