//
//  ProStore.swift
//
//  Rerack Pro über StoreKit 2 (01.11.2026): Produkte laden, kaufen, wiederherstellen, Berechtigung prüfen.
//  Konzept (Joshi): Pro verkauft mehr Hilfe und gemeinsames Training, nie den Zugang zum eigenen Training.
//  Tracking, Verlauf, Statistik, XP, Comeback und Export bleiben immer kostenlos.
//  Ausgeschaltet über `FeatureFlags.proPaywall`: Dann ist jede Pro-Funktion frei und es wird nichts geladen.
//

import Foundation
import Observation
import StoreKit

/// Funktionen, die mit Pro freigeschaltet werden. `isAvailable` = schon gebaut. Die Paywall zeigt nur
/// gebaute Funktionen, weil Apple nichts bewerben lässt, was es in der App noch nicht gibt.
enum ProFeature: String, CaseIterable, Identifiable {
    case coach, trainTogetherHost, insights, splitSides, themes, widgets

    var id: String { rawValue }

    var isAvailable: Bool {
        switch self {
        case .splitSides, .coach: return true
        case .trainTogetherHost, .insights, .themes, .widgets: return false
        }
    }

    var title: String {
        switch self {
        case .coach: return L("Coach", "Coach")
        case .trainTogetherHost: return L("Train Together starten", "Host Train Together")
        case .insights: return L("Tiefe Auswertungen", "Deep insights")
        case .splitSides: return L("Seiten getrennt tracken", "Track sides separately")
        case .themes: return L("Themes und App-Icons", "Themes and app icons")
        case .widgets: return L("Widgets", "Widgets")
        }
    }

    var detail: String {
        switch self {
        case .coach: return L("Sagt dir, wann mehr Gewicht dran ist und ob Sätze oder Trainingstage fehlen.", "Tells you when to add weight and whether sets or training days are missing.")
        case .trainTogetherHost: return L("Gemeinsam trainieren, Eingeladene brauchen kein Pro.", "Train together, invited friends don't need Pro.")
        case .insights: return L("Muskelbalance, Plateaus, Jahresrückblick.", "Muscle balance, plateaus, year in review.")
        case .splitSides: return L("Links und rechts einzeln, die stärkere Seite wird zum Ziel.", "Left and right on their own, the stronger side sets the goal.")
        case .themes: return L("Andere Looks für die App und das Icon.", "Other looks for the app and its icon.")
        case .widgets: return L("Wochenziel und Serie auf dem Homescreen.", "Weekly goal and streak on your home screen.")
        }
    }

    var symbol: String {
        switch self {
        case .coach: return "wand.and.stars"
        case .trainTogetherHost: return "person.2.fill"
        case .insights: return "chart.xyaxis.line"
        case .splitSides: return "arrow.left.and.right"
        case .themes: return "paintpalette.fill"
        case .widgets: return "square.grid.2x2.fill"
        }
    }
}

@MainActor
@Observable
final class ProStore {
    static let shared = ProStore()

    /// Produkt-IDs, so in App Store Connect anzulegen (Abo-Gruppe „Rerack Pro“ + ein Kauf für immer).
    /// Preis-Vorschlag im Konzept: 3,99 € im Monat, 24,99 € im Jahr, 69,99 € für immer.
    static let monthlyID = "de.joshi.gymapp.pro.monthly"
    static let yearlyID = "de.joshi.gymapp.pro.yearly"
    static let lifetimeID = "de.joshi.gymapp.pro.lifetime"
    static let productIDs = [monthlyID, yearlyID, lifetimeID]

    /// Apples Standard-Nutzungsbedingungen (EULA). Apple verlangt vor einem Abo einen Link darauf.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// Datenschutzerklärung. **Vor dem Einschalten von Pro setzen**, Apple verlangt den Link auf der Paywall.
    static let privacyPolicyURL: URL? = nil

    private(set) var products: [Product] = []
    private(set) var hasPro = false
    private(set) var isLoadingProducts = false
    private(set) var isPurchasing = false
    /// Fehlertext für die Paywall, `nil` = alles gut.
    var errorText: String?

    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    private init() {}

    /// Ist diese Funktion nutzbar? Solange die Paywall aus ist, immer.
    func isUnlocked(_ feature: ProFeature) -> Bool {
        !FeatureFlags.proPaywall || hasPro
    }

    /// Beim App-Start: Käufe von anderen Geräten, Verlängerungen und Rückerstattungen mitbekommen.
    func start() {
        guard FeatureFlags.proPaywall, updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task { await refreshEntitlements() }
    }

    func loadProducts() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            // Reihenfolge fest: Jahr zuerst (Hauptangebot), dann Monat, dann für immer.
            let order = [Self.yearlyID, Self.monthlyID, Self.lifetimeID]
            products = loaded.sorted { (order.firstIndex(of: $0.id) ?? 9) < (order.firstIndex(of: $1.id) ?? 9) }
        } catch {
            errorText = L("Die Angebote konnten nicht geladen werden. Prüf deine Verbindung.",
                          "Couldn't load the offers. Check your connection.")
        }
    }

    /// Aktive Abos und der Kauf für immer zählen, zurückerstattete nicht.
    func refreshEntitlements() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            active = true
        }
        hasPro = active
    }

    /// `true`, wenn der Kauf durch ist. Abbrechen und „wartet auf Freigabe“ (z. B. Familienfreigabe) sind kein Fehler.
    func purchase(_ product: Product) async -> Bool {
        isPurchasing = true
        defer { isPurchasing = false }
        errorText = nil
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    errorText = L("Der Kauf konnte nicht bestätigt werden.", "The purchase couldn't be verified.")
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                return hasPro
            case .userCancelled, .pending:
                return false
            @unknown default:
                return false
            }
        } catch {
            errorText = L("Der Kauf hat nicht geklappt. Es wurde nichts abgebucht.",
                          "The purchase didn't go through. You were not charged.")
            return false
        }
    }

    func restore() async {
        errorText = nil
        do {
            try await AppStore.sync()
        } catch {
            errorText = L("Wiederherstellen hat nicht geklappt.", "Restoring didn't work.")
        }
        await refreshEntitlements()
        if !hasPro && errorText == nil {
            errorText = L("Keine früheren Käufe gefunden.", "No previous purchases found.")
        }
    }
}
