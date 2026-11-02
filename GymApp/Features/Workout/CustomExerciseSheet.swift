//
//  CustomExerciseSheet.swift
//
//  Fenster zum Anlegen einer eigenen Übung (Name, Gerät, Muskelgruppe).
//  Verhindert doppelte Namen und begrenzt den Namen auf 40 Zeichen.
//

import SwiftUI
import SwiftData

/// Eigene Übung anlegen: Name, Gerät, Muskelgruppe.
struct CustomExerciseSheet: View {
    /// Vorbelegung, z. B. aus dem Suchfeld.
    var initialName: String = ""
    /// Wird nach dem Speichern mit der neuen Übung aufgerufen.
    var onCreate: (Exercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var library: [Exercise]

    @State private var name = ""
    @State private var equipment = "Langhantel"
    @State private var muscle = "Brust"
    @FocusState private var nameFocused: Bool

    static let equipmentOptions = ["Langhantel", "Kurzhantel", "Maschine", "Kabelzug", "Körpergewicht", "Sonstiges"]
    static let muscleOptions = SeedData.muscles + ["Sonstiges"]
    private let maxNameLength = 40

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isDuplicate: Bool {
        library.contains {
            $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame
                || Names.show($0.name).caseInsensitiveCompare(trimmedName) == .orderedSame
        }
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && !isDuplicate
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GlowBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: L("Name", "Name"))
                        VStack(alignment: .leading, spacing: 6) {
                            TextField(L("z. B. Hip Thrust", "e.g. Hip Thrust"), text: $name)
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundStyle(Theme.fg)
                                .textInputAutocapitalization(.words)
                                .submitLabel(.done)
                                .focused($nameFocused)
                                .onChange(of: name) { _, new in
                                    if new.count > maxNameLength {
                                        name = String(new.prefix(maxNameLength))
                                    }
                                }
                            if isDuplicate && !trimmedName.isEmpty {
                                Text(L("Diese Übung gibt es schon in der Bibliothek.", "This exercise already exists in the library."))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.goldInk)
                            }
                        }
                        .glassCard(padding: 16)

                        SectionTitle(title: L("Gerät", "Equipment"))
                            .padding(.top, 6)
                        FlowLayout(spacing: 8) {
                            ForEach(Self.equipmentOptions, id: \.self) { option in
                                FilterChip(title: Names.show(option), selected: equipment == option, selectedFill: Theme.ember) {
                                    Haptics.tap()
                                    equipment = option
                                }
                            }
                        }

                        SectionTitle(title: L("Muskelgruppe", "Muscle group"))
                            .padding(.top, 6)
                        FlowLayout(spacing: 8) {
                            ForEach(Self.muscleOptions, id: \.self) { option in
                                FilterChip(title: Names.show(option), selected: muscle == option, selectedFill: Theme.data) {
                                    Haptics.tap()
                                    muscle = option
                                }
                            }
                        }

                        if !trimmedName.isEmpty {
                            HStack(spacing: 12) {
                                Image(systemName: "dumbbell.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(Theme.ember)
                                    .frame(width: 44, height: 44)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.emberSoft))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(trimmedName)
                                        .font(.system(size: 16, weight: .heavy))
                                        .foregroundStyle(Theme.fg)
                                    Text(Names.show(muscle) + " · " + Names.show(equipment))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Theme.muted)
                                }
                                Spacer()
                            }
                            .glassCard(radius: 20, padding: 12)
                            .padding(.top, 10)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel(L("Vorschau", "Preview") + ": " + trimmedName)
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .safeAreaInset(edge: .bottom) {
                Button(L("Übung speichern", "Save exercise")) {
                    save()
                }
                .buttonStyle(ChunkyButtonStyle())
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.45)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .navigationTitle(L("Eigene Übung", "Custom exercise"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
            }
            .onAppear {
                if name.isEmpty { name = String(initialName.prefix(maxNameLength)) }
                nameFocused = name.isEmpty
            }
        }
        .presentationDetents([.large])
    }

    private func save() {
        guard canSave else { return }
        let exercise = Exercise(name: trimmedName, muscle: muscle, equipment: equipment, isCustom: true)
        context.insert(exercise)
        try? context.save()
        Haptics.success()
        onCreate(exercise)
        dismiss()
    }
}
