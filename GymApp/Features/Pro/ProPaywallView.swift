//
//  ProPaywallView.swift
//
//  Paywall für Rerack Pro (01.11.2026). Erscheint nur, wenn jemand eine Pro-Funktion antippt, nie beim Start
//  oder nach dem Training. Fair nach dem Konzept: in einem Satz, was es bringt, ohne Countdown, ohne
//  vorausgewählten Test, Schließen jederzeit. Apple verlangt vor einem Abo Name, Laufzeit und Preis sowie
//  Links zu Nutzungsbedingungen und Datenschutz, dazu „Käufe wiederherstellen“.
//

import StoreKit
import SwiftUI

struct ProPaywallView: View {
    /// Die Funktion, die gerade angetippt wurde. `nil` = allgemein (z. B. aus den Einstellungen).
    var feature: ProFeature?

    @Environment(\.dismiss) private var dismiss
    @State private var store = ProStore.shared
    @State private var selectedID = ProStore.yearlyID

    private var features: [ProFeature] {
        ProFeature.allCases.filter(\.isAvailable)
    }

    var body: some View {
        ZStack {
            GlowBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    if let feature {
                        highlight(feature)
                    }
                    featureList
                    offers
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            buyButton
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.fg)
                    .frame(width: 44, height: 44)
                    .liquidGlass(in: Circle(), interactive: true)
            }
            .buttonStyle(.plain)
            .padding(16)
            .accessibilityLabel(L("Schließen", "Close"))
        }
        .task {
            await store.loadProducts()
        }
        .onChange(of: store.hasPro) { _, hasPro in
            if hasPro { dismiss() }
        }
    }

    // MARK: Inhalte

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(BuildInfo.appName) Pro")
                .font(AppFont.title(34))
                .foregroundStyle(Theme.fg)
            Text(L("Mehr Hilfe beim Stärkerwerden. Dein Training, dein Verlauf und deine Statistik bleiben immer kostenlos.",
                   "More help getting stronger. Your workouts, history and stats always stay free."))
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.trailing, 44)
    }

    private func highlight(_ feature: ProFeature) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: feature.symbol)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.ember)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Theme.emberSoft))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(feature.title)
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.fg)
                Text(feature.detail)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(padding: 16)
    }

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: L("In Pro enthalten", "Included in Pro"))
            ForEach(features.filter { $0 != feature }) { item in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: item.symbol)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.ember)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Theme.fg)
                        Text(item.detail)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var offers: some View {
        if store.products.isEmpty {
            HStack(spacing: 10) {
                if store.isLoadingProducts {
                    ProgressView()
                }
                Text(store.isLoadingProducts
                     ? L("Angebote werden geladen …", "Loading offers …")
                     : L("Pro ist gerade nicht verfügbar.", "Pro isn't available right now."))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(padding: 16)
        } else {
            VStack(spacing: 10) {
                ForEach(store.products, id: \.id) { product in
                    offerRow(product)
                }
            }
        }
    }

    private func offerRow(_ product: Product) -> some View {
        let selected = product.id == selectedID
        return Button {
            Haptics.tap()
            selectedID = product.id
        } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(selected ? Theme.ember : Theme.muted)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(periodTitle(product))
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.fg)
                    Text(periodDetail(product))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 8)
                Text(product.displayPrice)
                    .font(AppFont.number(22))
                    .foregroundStyle(Theme.fg)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(selected ? Theme.emberSoft : Theme.track)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? Theme.ember : Color.clear, lineWidth: 2)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let error = store.errorText {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.goldInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(L("Abos verlängern sich automatisch und lassen sich jederzeit in den Einstellungen deines Apple-Accounts kündigen. Nach dem Kündigen bleiben alle deine Daten erhalten.",
                   "Subscriptions renew automatically and can be cancelled any time in your Apple Account settings. Your data stays after cancelling."))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Button(L("Käufe wiederherstellen", "Restore purchases")) {
                    Task { await store.restore() }
                }
                Link(L("Nutzungsbedingungen", "Terms of Use"), destination: ProStore.termsURL)
                if let privacy = ProStore.privacyPolicyURL {
                    Link(L("Datenschutz", "Privacy"), destination: privacy)
                }
            }
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Theme.ember)
        }
    }

    private var buyButton: some View {
        let product = store.products.first { $0.id == selectedID }
        return Button {
            guard let product else { return }
            Task { _ = await store.purchase(product) }
        } label: {
            HStack(spacing: 10) {
                if store.isPurchasing {
                    ProgressView().tint(.white)
                }
                if let product {
                    Text(L("Weiter für \(product.displayPrice)", "Continue for \(product.displayPrice)"))
                } else {
                    Text(L("Pro holen", "Get Pro"))
                }
            }
        }
        .buttonStyle(ChunkyButtonStyle())
        .disabled(product == nil || store.isPurchasing)
    }

    // MARK: Texte

    private func periodTitle(_ product: Product) -> String {
        switch product.id {
        case ProStore.yearlyID: return L("Jährlich", "Yearly")
        case ProStore.monthlyID: return L("Monatlich", "Monthly")
        default: return L("Für immer", "Lifetime")
        }
    }

    private func periodDetail(_ product: Product) -> String {
        switch product.id {
        case ProStore.yearlyID: return L("Pro für 12 Monate, verlängert sich jährlich", "Pro for 12 months, renews yearly")
        case ProStore.monthlyID: return L("Pro für einen Monat, verlängert sich monatlich", "Pro for one month, renews monthly")
        default: return L("Einmal zahlen, kein Abo", "Pay once, no subscription")
        }
    }
}

extension View {
    /// Zeigt die Paywall für die Funktion, die in `feature` steht. Gesetzt wird sie nur, wenn
    /// `ProStore.shared.isUnlocked(_:)` `false` liefert, also nie, solange `FeatureFlags.proPaywall` aus ist.
    func proPaywall(_ feature: Binding<ProFeature?>) -> some View {
        sheet(item: feature) { item in
            ProPaywallView(feature: item)
        }
    }
}
