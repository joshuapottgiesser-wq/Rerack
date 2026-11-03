//
//  CrewViews.swift
//
//  Crews im Community-Tab: Liste, Einladung annehmen, Crew gründen, Freunde einladen (Link und QR-Code).
//  Die Crew selbst zeigt `CrewDetailView`.
//

import CloudKit
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Abschnitt „Crews“ im Community-Tab.
struct CrewSection: View {
    @State private var showCreate = false

    var body: some View {
        let service = CrewService.shared
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Crews")
                .padding(.top, 8)

            if !service.isAvailable {
                note(L("Crews sind in dieser Version noch nicht eingerichtet.", "Crews aren't set up in this version yet."))
            } else if service.accountProblem {
                note(L("Für Crews musst du auf dem iPhone bei iCloud angemeldet sein.", "Crews need you to be signed in to iCloud on your iPhone."))
            } else {
                if service.pendingInvite != nil {
                    CrewInviteCard()
                }
                if let error = service.lastError {
                    note(error)
                }
                ForEach(service.crews) { crew in
                    NavigationLink {
                        CrewDetailView(crewID: crew.id)
                    } label: {
                        CrewRow(crew: crew)
                    }
                    .buttonStyle(.plain)
                }
                if service.crews.isEmpty && service.pendingInvite == nil {
                    emptyText(loading: service.isLoading || !service.hasLoaded)
                }
                Button {
                    showCreate = true
                } label: {
                    Label(L("Crew gründen", "Start a crew"), systemImage: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Theme.trackStrong, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showCreate) {
            CrewCreateSheet()
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(radius: 20, padding: 14)
    }

    @ViewBuilder
    private func emptyText(loading: Bool) -> some View {
        if loading {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 44)
        } else {
            note(L("Kleine Gruppe per Einladung: Ihr seht, wer sein Wochenziel geschafft hat, und zieht euch gegenseitig mit. Pausen zählen nie als Versagen, Gewichte sieht niemand.",
                   "A small invite-only group: see who hit their weekly goal and pull each other along. Breaks never count as failure, nobody sees weights."))
        }
    }
}

private struct CrewRow: View {
    let crew: Crew

    var body: some View {
        let fire = crew.campfire(weekKey: CrewProgress.weekKey())
        HStack(spacing: 12) {
            CampfireIcon(progress: fire.target > 0 ? Double(fire.done) / Double(fire.target) : 0, size: 34)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.emberSoft))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(crew.name)
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                Text(L("\(crew.members.count) in der Crew · \(fire.done) von \(fire.target) Trainings",
                       "\(crew.members.count) in the crew · \(fire.done) of \(fire.target) workouts"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
        }
        .glassCard(radius: 22, padding: 14)
    }
}

/// Flamme, die sich von unten füllt. `progress` 0…1.
struct CampfireIcon: View {
    let progress: Double
    var size: CGFloat = 96

    var body: some View {
        let flame = Image(systemName: "flame.fill").resizable().scaledToFit()
        ZStack {
            flame.foregroundStyle(Theme.trackStrong)
            flame
                .foregroundStyle(Theme.ember)
                .mask(alignment: .bottom) {
                    GeometryReader { geo in
                        Rectangle()
                            .frame(height: geo.size.height * min(max(progress, 0), 1))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                }
        }
        .frame(width: size, height: size)
    }
}

/// Zustimmung, bevor jemand einer Crew beitritt. Sagt offen, was die anderen sehen.
private struct CrewInviteCard: View {
    @AppStorage(TogetherService.nameKey) private var name = ""

    var body: some View {
        let service = CrewService.shared
        let crewName = service.pendingInvite?.share[CKShare.SystemFieldKey.title] as? String ?? "Crew"
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Einladung: \(CrewNameFilter.display(crewName, fallback: "Crew"))", "Invite: \(CrewNameFilter.display(crewName, fallback: "Crew"))"))
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(Theme.fg)
            CrewConsentText()
            CrewNameField(name: $name)
            Button(L("Beitreten", "Join")) {
                Task { await service.acceptInvite(myName: name) }
            }
            .buttonStyle(ChunkyButtonStyle())
            .disabled(!CrewNameFilter.isAllowed(name) || service.isJoining)
            .opacity(CrewNameFilter.isAllowed(name) ? 1 : 0.5)
            Button(L("Nicht beitreten", "Don't join")) {
                service.declineInvite()
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(Theme.fg)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .glassCard(padding: 16)
    }
}

private struct CrewConsentText: View {
    var body: some View {
        Text(L("Deine Crew sieht deinen Namen, dein Wochenziel, deine Trainingstage, deine Serie und wie viele Rekorde du hattest. Keine Gewichte, keine Übungen, keine Uhrzeiten. Die Daten liegen in iCloud, verlassen kannst du die Crew jederzeit.",
               "Your crew sees your name, weekly goal, training days, streak and how many records you had. No weights, no exercises, no times. The data lives in iCloud, and you can leave anytime."))
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Eigener Name, derselbe wie bei Train Together.
private struct CrewNameField: View {
    @Binding var name: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(L("Dein Name", "Your name"), text: $name)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.fg)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
                .onChange(of: name) { _, new in
                    if new.count > CrewNameFilter.maxLength {
                        name = String(new.prefix(CrewNameFilter.maxLength))
                    }
                }
            if !name.isEmpty && !CrewNameFilter.isAllowed(name) {
                Text(L("Bitte wähl einen anderen Namen.", "Please choose a different name."))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ember)
            }
        }
    }
}

/// Neue Crew anlegen.
private struct CrewCreateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(TogetherService.nameKey) private var name = ""
    @State private var crewName = ""
    @State private var saving = false
    @State private var failed = false

    private var valid: Bool {
        CrewNameFilter.isAllowed(name) && CrewNameFilter.isAllowed(crewName)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    TextField(L("Name der Crew", "Crew name"), text: $crewName)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.fg)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.track))
                        .onChange(of: crewName) { _, new in
                            if new.count > CrewNameFilter.maxLength {
                                crewName = String(new.prefix(CrewNameFilter.maxLength))
                            }
                        }
                    if !crewName.isEmpty && !CrewNameFilter.isAllowed(crewName) {
                        Text(L("Bitte wähl einen anderen Namen.", "Please choose a different name."))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.ember)
                    }
                    CrewNameField(name: $name)
                    CrewConsentText()
                    Text(L("Alles liegt in deinem iCloud-Speicher. Wenn du die Crew auflöst, ist sie für alle weg.",
                           "Everything lives in your iCloud storage. If you dissolve the crew, it's gone for everyone."))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    if failed, let error = CrewService.shared.lastError {
                        Text(error)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ember)
                            .fixedSize(horizontal: false, vertical: true)
                            // Lässt sich kopieren und an Joshi bzw. Claude schicken.
                            .textSelection(.enabled)
                    }
                    Button {
                        saving = true
                        failed = false
                        Task {
                            let created = await CrewService.shared.createCrew(name: crewName, myName: name)
                            saving = false
                            if created {
                                dismiss()
                            } else {
                                failed = true
                            }
                        }
                    } label: {
                        if saving {
                            ProgressView().tint(Theme.onAccent)
                        } else {
                            Text(L("Crew gründen", "Start crew"))
                        }
                    }
                    .buttonStyle(ChunkyButtonStyle())
                    .disabled(!valid || saving)
                    .opacity(valid ? 1 : 0.5)
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle(L("Crew gründen", "Start a crew"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("Abbrechen", "Cancel")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}

/// Freunde einladen: Link teilen oder im Gym den QR-Code zeigen. Eine Liste von Leuten in der Nähe gibt es bewusst nicht.
struct CrewInviteSheet: View {
    let crew: Crew
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let url = crew.shareURL {
                        if let image = qrImage(url) {
                            Image(uiImage: image)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 240)
                                .padding(16)
                                // Immer weiß, sonst lesen Kameras den Code im Dunkelmodus schlecht.
                                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white))
                                .accessibilityLabel(L("QR-Code der Crew-Einladung", "QR code of the crew invite"))
                        }
                        Text(L("Im Gym zeigen: Mit der Kamera scannen und beitreten.", "Show it at the gym: scan with the camera and join."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                        ShareLink(item: url, message: Text(L("Komm in meine Rerack-Crew \(crew.name).", "Join my Rerack crew \(crew.name)."))) {
                            Label(L("Link teilen", "Share link"), systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(ChunkyButtonStyle())
                        Text(L("Wer den Link hat, kann beitreten. Teil ihn nur mit Leuten, die du kennst.", "Anyone with the link can join. Only share it with people you know."))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                    } else {
                        Text(L("Der Link ist gerade nicht verfügbar. Versuch es gleich noch einmal.", "The link isn't available right now. Try again in a moment."))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle(L("Freunde einladen", "Invite friends"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                            .fontWeight(.heavy)
                    }
                    .tint(Theme.ember)
                    .accessibilityLabel(L("Fertig", "Done"))
                }
            }
        }
        .presentationDetents([.large])
    }

    private func qrImage(_ url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}
