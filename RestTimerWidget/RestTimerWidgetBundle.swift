//
//  RestTimerWidgetBundle.swift
//
//  Einstiegspunkt der Widget-Erweiterung. Enthält nur die Live Activity des Pausentimers.
//

import SwiftUI
import WidgetKit

@main
struct RestTimerWidgetBundle: WidgetBundle {
    var body: some Widget {
        RestTimerLiveActivity()
    }
}
