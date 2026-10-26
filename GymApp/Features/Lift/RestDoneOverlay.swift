//
//  RestDoneOverlay.swift
//
//  Vollbild-Hinweis „Pause vorbei!“, wenn der Pausentimer abläuft, solange die App offen ist.
//  Schließt sich nach drei Sekunden oder per Tippen.
//

import SwiftUI

/// Animation, wenn die Pause abgelaufen ist: pulsierende Ringe, springendes Symbol, „Los geht's“.
/// Schließt sich nach ein paar Sekunden oder per Tippen.
struct RestDoneOverlay: View {
    let nextUp: String
    var onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    @State private var pop = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Theme.bg.opacity(0.35))
                .ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    if !reduceMotion {
                        ForEach(0..<3, id: \.self) { ring in
                            Circle()
                                .stroke(Theme.ember.opacity(0.55), lineWidth: 3)
                                .frame(width: 130, height: 130)
                                .scaleEffect(pulse ? 2.4 : 0.8)
                                .opacity(pulse ? 0 : 1)
                                .animation(
                                    .easeOut(duration: 1.6)
                                        .repeatForever(autoreverses: false)
                                        .delay(Double(ring) * 0.45),
                                    value: pulse
                                )
                        }
                    }

                    Circle()
                        .fill(
                            LinearGradient(colors: [Theme.gold, Theme.ember], startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: 130, height: 130)
                        .shadow(color: Theme.ember.opacity(0.45), radius: 24, y: 8)

                    Image(systemName: "bolt.fill")
                        .font(.system(size: 58, weight: .heavy))
                        .foregroundStyle(.white)
                        .rotationEffect(.degrees(pop ? 0 : -25))
                }
                .scaleEffect(pop ? 1 : 0.4)

                VStack(spacing: 6) {
                    Text(L("Pause vorbei!", "Rest is over!"))
                        .font(AppFont.title(34))
                        .foregroundStyle(Theme.fg)
                    Text(nextUp)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .opacity(pop ? 1 : 0)
                .offset(y: pop ? 0 : 16)

                Text(L("Tippen zum Schließen", "Tap to close"))
                    .font(AppFont.label)
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 8)
                    .opacity(pop ? 1 : 0)
            }
            .padding(24)
        }
        .contentShape(Rectangle())
        .onTapGesture { onClose() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(L("Schließt den Hinweis", "Closes the notice"))
        .task {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) {
                pop = true
            }
            pulse = true
            Haptics.success()
            try? await Task.sleep(nanoseconds: 250_000_000)
            Haptics.medium()
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled {
                onClose()
            }
        }
    }
}
