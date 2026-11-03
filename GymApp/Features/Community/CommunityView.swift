//
//  CommunityView.swift
//
//  Tab „Community“. Train Together und Crews sind echt (Joshi, 02.11.2026) und lösen die reine Vorschau ab.
//  Challenges für alle bleiben als „Bald“-Karte, solange `FeatureFlags.communityTeaser` an ist.
//  Vor dem App-Store-Start ausschalten oder durch die echte Funktion ersetzen: Apple lehnt
//  Platzhalter-Funktionen im App Store gern ab.
//

import SwiftData
import SwiftUI

struct CommunityView: View {
    @Environment(WorkoutCoordinator.self) private var coordinator
    /// Laufendes Training (höchstens eines, deshalb billig): Die Einladung trägt seinen Namen.
    @Query(filter: #Predicate<Workout> { $0.finishedAt == nil }, sort: \Workout.startedAt, order: .reverse)
    private var running: [Workout]
    @State private var showOptions = false

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Community")
                                .font(AppFont.title(32))
                                .foregroundStyle(Theme.fg)
                            Spacer()
                            SettingsButton()
                        }

                        trainTogether

                        CrewSection()

                        if FeatureFlags.communityTeaser {
                            soonCards
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .refreshable {
                    await CrewService.shared.refresh()
                }
                .tabContentEntrance()
            }
            .toolbar(.hidden, for: .navigationBar)
            // Erst hier spricht die App mit CloudKit, wer den Tab nie öffnet, merkt nichts davon.
            .task {
                await CrewService.shared.refresh()
            }
        }
    }

    // MARK: Train Together

    @ViewBuilder
    private var trainTogether: some View {
        TogetherPartnerBar()
        if TogetherService.shared.connection != .off, let workout = running.first {
            Button(L("Zum Training", "Go to workout")) {
                coordinator.present(workout)
            }
            .buttonStyle(ChunkyButtonStyle())
        }
        if !TogetherService.shared.isInSession {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "shareplay")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.data)
                        .accessibilityHidden(true)
                    Text(L("Zusammen trainieren", "Train together"))
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                }
                Text(L("Ein Plan für euch alle, und jeder trackt seine eigenen Sätze. Du siehst, wo die anderen gerade sind, und spürst, wenn du dran bist. Übungen nur für dich gehen auch.",
                       "One plan for all of you, everyone tracks their own sets. See where the others are and feel when it's your turn. Exercises just for you work too."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("Lad über Nachrichten oder FaceTime ein oder halte die iPhones aneinander. Alle brauchen Rerack und Internet.",
                       "Invite via Messages or FaceTime, or hold your iPhones together. Everyone needs Rerack and internet."))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)

                ShareLink(item: TrainTogetherActivity(title: running.first?.title ?? "Freies Training"),
                          preview: SharePreview(L("Zusammen trainieren", "Train together"))) {
                    Label(running.isEmpty ? L("Zusammen starten", "Start together") : L("Zum Training einladen", "Invite to workout"),
                          systemImage: "shareplay")
                }
                .buttonStyle(ChunkyButtonStyle())

                Button {
                    showOptions = true
                } label: {
                    Text(L("Name und Gewichte einstellen", "Set name and weights"))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            .glassCard(padding: 16)
            .sheet(isPresented: $showOptions) {
                TogetherOptionsSheet()
            }
        }
    }

    // MARK: Bald

    private var soonCards: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(L("Bald", "Soon"))
                    .font(AppFont.label)
                    // Hell: dunkles Orange, dunkel: helles Orange, damit es auf der Tönung lesbar bleibt.
                    .foregroundStyle(Color.adaptive(UIColor(hex: 0xB53A0C), UIColor(hex: 0xFF6A2E)))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.emberSoft, in: Capsule())
            }
            .padding(.top, 8)

            feature(icon: "flag.checkered",
                    color: Theme.data, soft: Theme.dataSoft,
                    title: L("Challenges für alle", "Challenges for everyone"),
                    text: L("Zeitlich begrenzte Challenges, bei denen alle mitmachen können, mit einem Abzeichen, das dir bleibt.",
                            "Time-limited challenges anyone can join, with a badge you keep forever."))

            Text(L("Was wünschst du dir noch? Schreib es uns über das TestFlight-Feedback.",
                   "What else would you like? Tell us through TestFlight feedback."))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
                .padding(.top, 4)
        }
    }

    /// Eine geplante Funktion als Karte: Symbol, Titel, kurzer Text.
    private func feature(icon: String, color: Color, soft: Color, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 44, height: 44)
                .background(soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .glassCard(padding: 16)
        .accessibilityElement(children: .combine)
    }
}
