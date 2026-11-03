//
//  CrewSceneDelegate.swift
//
//  Öffnet jemand einen Crew-Link, meldet iOS das nur an einen Scene Delegate, nicht an SwiftUI.
//  Der App Delegate hängt ihn ein, alles andere bleibt bei SwiftUI. Beigetreten wird erst nach
//  der Zustimmung im Community-Tab (`CrewInviteCard`).
//

import CloudKit
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = CrewSceneDelegate.self
        return configuration
    }
}

final class CrewSceneDelegate: NSObject, UIWindowSceneDelegate {
    /// App lief noch nicht.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            CrewService.shared.received(invite: metadata)
        }
    }

    /// App lief schon.
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        CrewService.shared.received(invite: cloudKitShareMetadata)
    }
}
