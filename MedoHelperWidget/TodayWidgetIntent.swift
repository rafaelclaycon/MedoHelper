//
//  TodayWidgetIntent.swift
//  MedoHelperWidget
//

import AppIntents
import WidgetKit

/// What Edit Widget shows for Hoje.
struct TodayWidgetIntent: WidgetConfigurationIntent {

    static let title: LocalizedStringResource = "Hoje"
    static let description = IntentDescription("Avisa quando os usuários de hoje passam de um número.")

    /// Empty or zero means no notification.
    @Parameter(title: "Avisar ao passar de", description: "Usuários hoje. Deixe vazio para não ser avisado.")
    var usersThreshold: Int?
}
