//
//  MedoHelperApp.swift
//  MedoHelper
//
//  Created by Rafael Schmitt on 24/05/22.
//

import SwiftUI
import UserNotifications

// MARK: - Server Configuration

/// Production, unless the scheme passes `-USE_DEV_SERVER` (the dev VM) or
/// `-USE_LOCAL_SERVER` (a server running on this Mac). With both on, the local one wins.
public let baseURL: String = {
    let arguments = CommandLine.arguments
    if arguments.contains("-USE_LOCAL_SERVER") {
        return "http://127.0.0.1:8080/"
    }
    if arguments.contains("-USE_DEV_SERVER") {
        return "https://api.medodelirioios.club/"
    }
    return "https://api.medodelirioios.com/"
}()
public let serverPath: String = baseURL + "api/"

// Note: API passwords are now stored in Secrets.xcconfig and accessed via the Secrets enum.
// See MedoHelper/Configuration/Secrets.xcconfig.template for setup instructions.

@main
struct MedoHelperApp: App {

    var body: some Scene {
        WindowGroup {
            MainView()
                .task {
                    // For the Hoje widget's daily users notification: a widget can't ask
                    // for permission itself. The system only shows the prompt once.
                    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                }
        }
    }
}
