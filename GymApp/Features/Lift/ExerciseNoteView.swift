//
//  ExerciseNoteView.swift
//
//  Notiz zur Übung im Lift-Fenster (Joshi, 27.10.2026), z. B. Einstellung der Maschine.
//  Mit Notiz: Karte mit dem Text, antippen zum Bearbeiten. Ohne Notiz: kleiner Knopf „Einstellung notieren“.
//

import SwiftUI

/// Zeigt die Notiz einer Übung oder einen Knopf, um eine anzulegen.
struct ExerciseNoteRow: View {
    /// Gespeicherter (deutscher) Übungsname.
    let exercise: String

    @State private var editing = false
    private let store = ExerciseNoteStore.shared

    var body: some View {
        let note = store.note(for: exercise)
        Button {
            Haptics.tap()
            editing = true
        } label: {
            if let note {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.violet)
                        .padding(.top, 2)
                        .accessibilityHidden(true)
                    Text(note)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Image(systemName: "pencil")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 3)
                        .accessibilityHidden(true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.violetSoft))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                Label(L("Einstellung notieren", "Add setup note"), systemImage: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(note == nil ? L("Einstellung notieren", "Add setup note") : L("Notiz zur Übung", "Exercise note"))
        .accessibilityValue(note ?? "")
        .accessibilityHint(note == nil ? "" : L("Zum Bearbeiten antippen", "Tap to edit"))
        .sheet(isPresented: $editing) {
            ExerciseNoteSheet(exercise: exercise)
        }
    }
}

/// Notiz bearbeiten: ein Textfeld, Speichern, Löschen.
struct ExerciseNoteSheet: View {
    let exercise: String

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool
    private let store = ExerciseNoteStore.shared

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Wie ist die Maschine eingestellt? Die Notiz erscheint bei dieser Übung jedes Mal wieder.",
                           "How is the machine set up? The note shows up for this exercise every time."))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .trailing, spacing: 6) {
                        TextField(L("z. B. Sitz 4, Lehne 2, Griff außen", "e.g. seat 4, back 2, wide grip"),
                                  text: $text, axis: .vertical)
                            .lineLimit(3...6)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.fg)
                            .focused($focused)
                            .onChange(of: text) { _, new in
                                if new.count > ExerciseNoteStore.maxLength {
                                    text = String(new.prefix(ExerciseNoteStore.maxLength))
                                }
                            }
                        Text("\(text.count)/\(ExerciseNoteStore.maxLength)")
                            .font(AppFont.label)
                            .foregroundStyle(Theme.muted)
                            .monospacedDigit()
                    }
                    .glassCard(padding: 16)

                    if store.note(for: exercise) != nil {
                        Button(role: .destructive) {
                            store.setNote("", for: exercise)
                            dismiss()
                        } label: {
                            Label(L("Notiz löschen", "Delete note"), systemImage: "trash")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }

                    Spacer()
                }
                .padding(16)
            }
            .navigationTitle(Names.show(exercise))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Speichern", "Save")) {
                        Haptics.success()
                        store.setNote(text, for: exercise)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                text = store.note(for: exercise) ?? ""
                focused = true
            }
        }
        .presentationDetents([.medium, .large])
    }
}
